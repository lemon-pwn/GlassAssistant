#import <Foundation/Foundation.h>
#import "XFeatureArchive.h"
#import "XGlassStore.h"

static NSUInteger checkCount=0;
static void Check(BOOL value,NSString *message){if(!value){fprintf(stderr,"FAIL: %s\n",message.UTF8String);exit(1);}checkCount++;}
@interface XFixtureValue:NSObject<NSCoding>
@property(nonatomic,strong) id value;
@end
@implementation XFixtureValue
- (void)encodeWithCoder:(NSCoder *)c{[c encodeObject:self.value forKey:@"value"];}
- (instancetype)initWithCoder:(NSCoder *)c{if((self=[super init]))self.value=[c decodeObjectForKey:@"value"];return self;}
@end
@interface XFixtureConfig:NSObject<NSCoding>
@property(nonatomic,strong) NSDictionary *values;
@end
@implementation XFixtureConfig
- (void)encodeWithCoder:(NSCoder *)c{[c encodeObject:self.values forKey:@"values"];}
- (instancetype)initWithCoder:(NSCoder *)c{if((self=[super init]))self.values=[c decodeObjectForKey:@"values"];return self;}
@end
@interface XFixtureRoot:NSObject<NSCoding>
@property(nonatomic,copy) NSString *accountID;
@property(nonatomic,strong) XFixtureConfig *config;
@property(nonatomic,strong) XFixtureConfig *overrideConfig;
@end
@implementation XFixtureRoot
- (void)encodeWithCoder:(NSCoder *)c{[c encodeObject:self.accountID forKey:@"accountID"];[c encodeObject:self.config forKey:@"config"];[c encodeObject:self.overrideConfig forKey:@"overrideConfig"];}
- (instancetype)initWithCoder:(NSCoder *)c{if((self=[super init])){self.accountID=[c decodeObjectForKey:@"accountID"];self.config=[c decodeObjectForKey:@"config"];self.overrideConfig=[c decodeObjectForKey:@"overrideConfig"];}return self;}
@end
static XFixtureValue *Value(id raw){XFixtureValue *v=[XFixtureValue new];v.value=raw;return v;}
static NSData *Encode(XFixtureRoot *r){
    NSKeyedArchiver *a=[[NSKeyedArchiver alloc] initRequiringSecureCoding:NO];
    [a setClassName:@"TFSFeatureSwitches" forClass:XFixtureRoot.class];
    [a setClassName:@"TFSFeatureSwitchesConfig" forClass:XFixtureConfig.class];
    [a setClassName:@"TFSFeatureSwitchesValue" forClass:XFixtureValue.class];
    [a encodeObject:r forKey:NSKeyedArchiveRootObjectKey];[a finishEncoding];return a.encodedData;
}
static NSData *Fixture(NSString *account,BOOL withOverride){
    XFixtureRoot *r=[XFixtureRoot new];r.accountID=account;r.config=[XFixtureConfig new];
    r.config.values=@{@"unrelated.alpha":Value(@"preserved"),@"unrelated.beta":Value(@42)};
    if(withOverride){r.overrideConfig=[XFixtureConfig new];r.overrideConfig.values=@{@"unrelated.override":Value(@"keep")};}
    return Encode(r);
}
static XFixtureRoot *Decode(NSData *data){
    NSKeyedUnarchiver *u=[[NSKeyedUnarchiver alloc] initForReadingFromData:data error:NULL];u.requiresSecureCoding=NO;
    [u setClass:XFixtureRoot.class forClassName:@"TFSFeatureSwitches"];
    [u setClass:XFixtureConfig.class forClassName:@"TFSFeatureSwitchesConfig"];
    [u setClass:XFixtureValue.class forClassName:@"TFSFeatureSwitchesValue"];
    return [u decodeObjectForKey:NSKeyedArchiveRootObjectKey];
}
static NSData *WithValues(NSData *data,NSDictionary *server,NSDictionary *overrides){
    XFixtureRoot *r=Decode(data);
    NSMutableDictionary *values=[r.config.values mutableCopy];
    for(NSString *key in server)values[key]=Value(server[key]);
    r.config.values=values;
    if(overrides){
        if(!r.overrideConfig)r.overrideConfig=[XFixtureConfig new];
        values=[r.overrideConfig.values mutableCopy]?:[NSMutableDictionary dictionary];
        for(NSString *key in overrides)values[key]=Value(overrides[key]);
        r.overrideConfig.values=values;
    }
    return Encode(r);
}
static NSDictionary *RawOverrides(NSData *data){
    NSMutableDictionary *raw=[NSMutableDictionary dictionary];
    [Decode(data).overrideConfig.values enumerateKeysAndObjectsUsingBlock:^(NSString *key,XFixtureValue *value,BOOL *stop){raw[key]=value.value;}];
    return raw;
}
static NSString *BaselinePath(NSString *root,NSString *account){
    NSString *directory=[root stringByAppendingPathComponent:@"Backups/OriginalSettings"];
    for(NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:directory error:NULL]){
        NSString *path=[directory stringByAppendingPathComponent:name];
        if([[NSDictionary dictionaryWithContentsOfFile:path][@"account"] isEqual:account])return path;
    }
    return nil;
}
int main(int argc,char **argv){@autoreleasepool{
    NSError *error=nil;
    NSData *original=Fixture(@"account_A-12345",YES),*enabled=[XFeatureArchive patchData:original enabled:YES error:&error];
    Check(enabled!=nil,error.localizedDescription);
    Check([[XFeatureArchive stateFromData:enabled error:&error][@"enabled"] boolValue],@"两个条件同时开启");
    XFixtureRoot *decoded=Decode(enabled);
    Check([decoded.accountID isEqual:@"account_A-12345"],@"官方解档保留账号");
    Check([[(XFixtureValue *)decoded.overrideConfig.values[XGlassMainKey] value] boolValue],@"官方解档可读取主开关");
    Check([[(XFixtureValue *)decoded.overrideConfig.values[XGlassSecondKey] value] length]==156,@"官方解档可读取第二条件");
    Check([[(XFixtureValue *)decoded.config.values[@"unrelated.alpha"] value] isEqual:@"preserved"],@"保留服务器原始配置");
    Check([[(XFixtureValue *)decoded.overrideConfig.values[@"unrelated.override"] value] isEqual:@"keep"],@"保留其他覆盖值");
    NSData *restored=[XFeatureArchive restoreData:enabled original:original error:&error];decoded=Decode(restored);
    Check(decoded.overrideConfig.values[XGlassMainKey]==nil && decoded.overrideConfig.values[XGlassSecondKey]==nil,@"恢复原本不存在的两个覆盖键");
    Check(decoded.overrideConfig.values.count==1,@"恢复不影响其他覆盖键");
    Check([XFeatureArchive restoreData:enabled original:Fixture(@"another-12345",NO) error:&error]==nil,@"拒绝跨账号恢复");
    Check([XFeatureArchive patchData:[@"bad" dataUsingEncoding:NSUTF8StringEncoding] enabled:YES error:&error]==nil,@"拒绝损坏归档");

    Check([XGlassNoHighlightsKey isEqual:@"ios_liquid_glass_tab_bar_no_highlights_enabled"] && [XGlassHighlightsSettingKey isEqual:@"ios_liquid_glass_tab_bar_highlights_setting_enabled"],@"新增键与已验证客户端名称一致");
    NSDictionary *raw=RawOverrides(enabled);
    Check(CFGetTypeID((__bridge CFTypeRef)raw[XGlassNoHighlightsKey])==CFBooleanGetTypeID() && ![raw[XGlassNoHighlightsKey] boolValue],@"关闭禁用高亮项，类型为布尔 false");
    Check(CFGetTypeID((__bridge CFTypeRef)raw[XGlassHighlightsSettingKey])==CFBooleanGetTypeID() && [raw[XGlassHighlightsSettingKey] boolValue],@"强制覆盖高亮设置项，类型为布尔 true");
    Check([[XFeatureArchive stateFromData:enabled error:&error][@"highlightsOverridesReady"] boolValue],@"两项覆盖满足高亮配置条件");
    NSData *serverDefaults=WithValues(original,@{XGlassNoHighlightsKey:@NO,XGlassHighlightsSettingKey:@YES},nil);
    Check(![[XFeatureArchive stateFromData:serverDefaults error:&error][@"highlightsOverridesReady"] boolValue],@"服务端当前值正确也不能代替显式覆盖");
    NSData *forced=[XFeatureArchive patchData:serverDefaults enabled:YES error:&error];
    Check([RawOverrides(forced)[XGlassNoHighlightsKey] isEqual:@NO] && [RawOverrides(forced)[XGlassHighlightsSettingKey] isEqual:@YES],@"服务器默认值相同时仍追加两个覆盖键");
    NSData *highlightsOriginal=WithValues(original,@{XGlassNoHighlightsKey:@YES,XGlassHighlightsSettingKey:@YES},@{XGlassNoHighlightsKey:@YES,XGlassHighlightsSettingKey:@NO});
    NSData *highlightsOn=[XFeatureArchive patchData:highlightsOriginal enabled:YES error:&error];
    Check([RawOverrides(highlightsOn)[XGlassNoHighlightsKey] isEqual:@NO] && [RawOverrides(highlightsOn)[XGlassHighlightsSettingKey] isEqual:@YES],@"已有相反灰度值会被覆盖");
    Check([[(XFixtureValue *)Decode(highlightsOn).config.values[XGlassNoHighlightsKey] value] isEqual:@YES],@"不修改服务器配置中共享的 true 对象");
    NSData *again=[XFeatureArchive patchData:highlightsOn enabled:YES error:&error];
    Check([RawOverrides(again) isEqual:RawOverrides(highlightsOn)],@"重复开启的目标值与其他覆盖值保持一致");
    NSData *later=WithValues(highlightsOn,nil,@{@"server.later":@"keep-later"});
    NSData *highlightsRestored=[XFeatureArchive restoreData:later original:highlightsOriginal error:&error];
    raw=RawOverrides(highlightsRestored);
    Check([raw[XGlassNoHighlightsKey] isEqual:@YES] && [raw[XGlassHighlightsSettingKey] isEqual:@NO],@"恢复新增项原有的相反值");
    Check([raw[@"server.later"] isEqual:@"keep-later"] && [raw[@"unrelated.override"] isEqual:@"keep"],@"恢复保留后续无关覆盖项");
    Check(!raw[XGlassMainKey] && !raw[XGlassSecondKey],@"恢复保留原有主开关和第二条件语义");
    NSData *split=[XFeatureArchive restoreData:later original:original highlightsOriginal:highlightsOriginal error:&error];
    Check([RawOverrides(split)[XGlassNoHighlightsKey] isEqual:@YES] && !RawOverrides(split)[XGlassMainKey],@"分别从旧版基线和首次高亮基线恢复");
    Check(![XFeatureArchive restoreData:enabled original:original highlightsOriginal:Fixture(@"another-12345",NO) error:&error],@"拒绝跨账号高亮基线");
    for(NSString *key in @[XGlassNoHighlightsKey,XGlassHighlightsSettingKey])for(id invalid in @[@"true",@1]){
        NSData *bad=WithValues(original,nil,@{key:invalid});
        Check(![XFeatureArchive stateFromData:bad error:&error],@"拒绝字符串或整数型高亮灰度");
        Check(![XFeatureArchive patchData:bad enabled:YES error:&error],@"类型异常不继续改写");
        Check(![XFeatureArchive restoreData:enabled original:bad error:&error],@"异常原始值不写回归档");
    }
    XFixtureRoot *legacyRoot=Decode(enabled);
    NSMutableDictionary *legacyValues=[legacyRoot.overrideConfig.values mutableCopy];
    [legacyValues removeObjectForKey:XGlassNoHighlightsKey];[legacyValues removeObjectForKey:XGlassHighlightsSettingKey];legacyRoot.overrideConfig.values=legacyValues;
    NSDictionary *legacyState=[XFeatureArchive stateFromData:Encode(legacyRoot) error:&error];
    Check([legacyState[@"enabled"] boolValue] && ![legacyState[@"highlightsOverridesReady"] boolValue],@"区分旧版已开启玻璃与尚未补齐高亮");

    NSFileManager *fs=NSFileManager.defaultManager;NSString *root=[NSTemporaryDirectory() stringByAppendingPathComponent:[@"XGlassFixture-" stringByAppendingString:NSUUID.UUID.UUIDString]];
    setenv("X_GLASS_FIXTURE",root.UTF8String,1);setenv("X_GLASS_BACKUP_ROOT",[root stringByAppendingPathComponent:@"Backups"].UTF8String,1);
    NSString *directory=[root stringByAppendingPathComponent:@"Documents/com.twitter.TFSFeatureSwitches.config"],*prefPath=[root stringByAppendingPathComponent:@"Library/Preferences/com.atebits.Tweetie2.plist"];
    [fs createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL];
    [fs createDirectoryAtPath:prefPath.stringByDeletingLastPathComponent withIntermediateDirectories:YES attributes:nil error:NULL];
    NSString *a=[directory stringByAppendingPathComponent:@"app.featureswitches.4.account_A-12345"],*b=[directory stringByAppendingPathComponent:@"app.featureswitches.4.account_B-98765"];
    [original writeToFile:a atomically:YES];[Fixture(@"account_B-98765",NO) writeToFile:b atomically:YES];
    [@{@"currentAccountID":@"account_A-12345",@"previousApplicationVersion":@"12.53",@"T1LiquidGlassRedesignPersistedGate":@NO,@"LiquidGlassTabBarHighlightsEnabled":@NO,@"unrelated":@"keep"} writeToFile:prefPath atomically:YES];
    NSData *bOriginal=[NSData dataWithContentsOfFile:b],*prefOriginal=[NSData dataWithContentsOfFile:prefPath];
    NSString *userBackup=[a stringByAppendingString:@".se2highlightbak"];
    [original writeToFile:userBackup atomically:YES];
    NSDictionary *initial=XGlassInspect(root);
    Check([initial[@"ok"] boolValue] && [initial[@"accounts"] count]==2,@"读取账号并忽略用户的 se2highlightbak 备份");
    Check([prefOriginal isEqual:[NSData dataWithContentsOfFile:prefPath]] && [original isEqual:[NSData dataWithContentsOfFile:a]],@"检测不写账号文件或本地偏好");
    Check(![fs fileExistsAtPath:[root stringByAppendingPathComponent:@"Backups"]],@"检测不创建或迁移原始备份");
    NSDictionary *reply=XGlassSetEnabled(root,@"account_A-12345",YES);Check([reply[@"ok"] boolValue],reply[@"message"]);
    Check([[NSDictionary dictionaryWithContentsOfFile:prefPath][@"T1LiquidGlassRedesignPersistedGate"] boolValue],@"当前账号开启时准备启动缓存");
    Check([bOriginal isEqual:[NSData dataWithContentsOfFile:b]],@"不修改其他账号文件");
    NSDictionary *activePrefs=[NSDictionary dictionaryWithContentsOfFile:prefPath];
    Check([activePrefs[@"LiquidGlassTabBarHighlightsEnabled"] isEqual:@YES] && CFGetTypeID((__bridge CFTypeRef)activePrefs[@"LiquidGlassTabBarHighlightsEnabled"])==CFBooleanGetTypeID(),@"当前账号写入布尔型本地高亮开关");
    Check([activePrefs[@"unrelated"] isEqual:@"keep"],@"保留其他本地偏好");
    NSArray *activeAccounts=XGlassInspect(root)[@"accounts"];
    Check([activeAccounts[0][@"highlightsReady"] boolValue],@"当前账号灰度与本地高亮都已就绪");
    Check([XGlassSetEnabled(root,@"account_A-12345",NO)[@"ok"] boolValue],@"关闭液态玻璃");
    raw=RawOverrides([NSData dataWithContentsOfFile:a]);
    Check([raw[XGlassMainKey] isEqual:@NO] && !raw[XGlassSecondKey] && !raw[XGlassNoHighlightsKey] && !raw[XGlassHighlightsSettingKey],@"关闭主开关并还原另外三项原始覆盖");
    Check([[NSDictionary dictionaryWithContentsOfFile:prefPath][@"LiquidGlassTabBarHighlightsEnabled"] isEqual:@NO],@"关闭时恢复原始本地 false");
    Check([XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"关闭后可再次开启四项配置");
    NSString *aliasRoot=[root hasPrefix:@"/var/"]?[@"/private" stringByAppendingString:root]:root;
    Check(![aliasRoot isEqual:aliasRoot.stringByStandardizingPath],@"回归夹具具有真实的 Foundation 路径别名");
    setenv("X_GLASS_FIXTURE",aliasRoot.UTF8String,1);
    NSDictionary *aliasState=XGlassInspect(aliasRoot);
    Check([aliasState[@"ok"] boolValue] && [aliasState[@"accounts"] count]==2,@"合法 /private/var 别名可识别 X 账号");
    Check([XGlassRestoreOriginal(aliasRoot,@"account_A-12345")[@"ok"] boolValue],@"跨路径别名可恢复已有原始备份");
    setenv("X_GLASS_FIXTURE",root.UTF8String,1);
    Check([XGlassRestoreOriginal(root,@"account_A-12345")[@"ok"] boolValue],@"账号可恢复");
    Check(![[NSDictionary dictionaryWithContentsOfFile:prefPath][@"T1LiquidGlassRedesignPersistedGate"] boolValue],@"恢复原始启动缓存");
    Check([[NSDictionary dictionaryWithContentsOfFile:prefPath][@"LiquidGlassTabBarHighlightsEnabled"] isEqual:@NO],@"恢复原始本地高亮设置");
    NSData *inactivePreferences=[NSData dataWithContentsOfFile:prefPath];
    Check([XGlassSetEnabled(root,@"account_B-98765",YES)[@"ok"] boolValue],@"可预先配置未登录账号");
    Check(![[NSDictionary dictionaryWithContentsOfFile:prefPath][@"T1LiquidGlassRedesignPersistedGate"] boolValue],@"未登录账号不改变当前全局缓存");
    Check([inactivePreferences isEqual:[NSData dataWithContentsOfFile:prefPath]],@"预设其他账号不重编码偏好文件");
    NSString *bBaseline=BaselinePath(root,@"account_B-98765");
    Check(![NSDictionary dictionaryWithContentsOfFile:bBaseline][@"highlightsPreferenceCaptured"],@"预设账号不提前捕获当前账号的高亮偏好基线");
    Check([XGlassSetEnabled(root,@"account_B-98765",NO)[@"ok"] boolValue] && [XGlassRestoreOriginal(root,@"account_B-98765")[@"ok"] boolValue],@"未登录账号可关闭及恢复");
    Check([inactivePreferences isEqual:[NSData dataWithContentsOfFile:prefPath]],@"关闭及恢复其他账号仍不改全局偏好");
    NSMutableDictionary *switched=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];
    switched[@"currentAccountID"]=@"account_B-98765";switched[@"LiquidGlassTabBarHighlightsEnabled"]=@YES;[switched writeToFile:prefPath atomically:YES];
    Check([XGlassSetEnabled(root,@"account_B-98765",YES)[@"ok"] boolValue],@"切换后为当前账号捕获本地偏好");
    Check([[NSDictionary dictionaryWithContentsOfFile:bBaseline][@"highlightsPreferenceValue"] isEqual:@YES],@"捕获切换后的真实值，不使用预设时的 false");
    Check([XGlassSetEnabled(root,@"account_B-98765",NO)[@"ok"] boolValue],@"关闭已切换账号");
    Check([[NSDictionary dictionaryWithContentsOfFile:prefPath][@"LiquidGlassTabBarHighlightsEnabled"] isEqual:@YES],@"关闭保留首次操作时原有的 true");
    switched=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];switched[@"currentAccountID"]=@"account_A-12345";switched[@"LiquidGlassTabBarHighlightsEnabled"]=@NO;[switched writeToFile:prefPath atomically:YES];
    NSData *before=[NSData dataWithContentsOfFile:a];prefOriginal=[NSData dataWithContentsOfFile:prefPath];
    setenv("X_GLASS_FAIL_WRITE_SUFFIX",".plist",1);
    Check(![XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"模拟偏好写入失败");
    Check([before isEqual:[NSData dataWithContentsOfFile:a]] && [prefOriginal isEqual:[NSData dataWithContentsOfFile:prefPath]],@"双文件失败回滚");
    unsetenv("X_GLASS_FAIL_WRITE_SUFFIX");
    setenv("X_GLASS_PARTIAL_WRITE_SUFFIX",".plist",1);
    Check(![XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"模拟本地高亮所在偏好文件部分写入失败");
    Check([before isEqual:[NSData dataWithContentsOfFile:a]] && [prefOriginal isEqual:[NSData dataWithContentsOfFile:prefPath]],@"部分写入失败后回滚完整账号文件与本地偏好");
    unsetenv("X_GLASS_PARTIAL_WRITE_SUFFIX");
    NSMutableDictionary *unsupported=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];
    unsupported[@"previousApplicationVersion"]=@"12.54";[unsupported writeToFile:prefPath atomically:YES];
    Check([XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"新版本归档兼容时允许开启");
    Check([[XFeatureArchive stateFromData:[NSData dataWithContentsOfFile:a] error:&error][@"enabled"] boolValue],@"新版本灰度归档已开启");
    NSString *aBaseline=BaselinePath(root,@"account_A-12345");
    NSMutableDictionary *legacyRecord=[[NSDictionary dictionaryWithContentsOfFile:aBaseline] mutableCopy];
    NSData *oldMainBaseline=legacyRecord[@"archive"];
    for(NSString *key in @[@"highlightsArchive",@"highlightsPreferenceCaptured",@"highlightsPreferenceExisted",@"highlightsPreferenceValue"])[legacyRecord removeObjectForKey:key];
    NSData *currentHighBaseline=WithValues([NSData dataWithContentsOfFile:a],nil,@{XGlassNoHighlightsKey:@YES,XGlassHighlightsSettingKey:@NO});
    [currentHighBaseline writeToFile:a atomically:YES];
    NSMutableDictionary *currentPrefs=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];currentPrefs[@"LiquidGlassTabBarHighlightsEnabled"]=@NO;[currentPrefs writeToFile:prefPath atomically:YES];
    [legacyRecord writeToFile:aBaseline atomically:YES];
    NSData *legacyRecordData=[NSData dataWithContentsOfFile:aBaseline],*legacyPrefs=[NSData dataWithContentsOfFile:prefPath];
    Check([XGlassInspect(root)[@"ok"] boolValue],@"旧版备份仍可读取");
    Check([legacyRecordData isEqual:[NSData dataWithContentsOfFile:aBaseline]] && [legacyPrefs isEqual:[NSData dataWithContentsOfFile:prefPath]] && [currentHighBaseline isEqual:[NSData dataWithContentsOfFile:a]],@"旧备份检测不补写任何文件");
    Check([XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"首次手动开启补全旧备份");
    NSDictionary *migrated=[NSDictionary dictionaryWithContentsOfFile:aBaseline];
    Check([migrated[@"archive"] isEqual:oldMainBaseline] && [migrated[@"highlightsArchive"] isEqual:currentHighBaseline],@"保留原有两项基线并单独保存新增项原始归档");
    Check([migrated[@"highlightsPreferenceValue"] isEqual:@NO],@"旧版基线补存本地高亮原始 false");
    Check([XGlassSetEnabled(root,@"account_A-12345",NO)[@"ok"] boolValue],@"关闭兼容已迁移的旧备份");
    raw=RawOverrides([NSData dataWithContentsOfFile:a]);
    Check([raw[XGlassNoHighlightsKey] isEqual:@YES] && [raw[XGlassHighlightsSettingKey] isEqual:@NO] && [raw[XGlassMainKey] isEqual:@NO] && !raw[XGlassSecondKey],@"关闭分别还原新旧两批字段");
    Check([XGlassRestoreOriginal(root,@"account_A-12345")[@"ok"] boolValue],@"恢复兼容已迁移的旧备份");
    raw=RawOverrides([NSData dataWithContentsOfFile:a]);
    Check(!raw[XGlassMainKey] && [raw[XGlassNoHighlightsKey] isEqual:@YES],@"恢复保持旧总开关缺省与新增项原始值");
    NSData *manualHighlights=WithValues([NSData dataWithContentsOfFile:a],nil,@{XGlassNoHighlightsKey:@NO,XGlassHighlightsSettingKey:@YES});
    [manualHighlights writeToFile:a atomically:YES];
    currentPrefs=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];currentPrefs[@"LiquidGlassTabBarHighlightsEnabled"]=@YES;[currentPrefs writeToFile:prefPath atomically:YES];
    [legacyRecord writeToFile:aBaseline atomically:YES];
    Check([XGlassRestoreOriginal(root,@"account_A-12345")[@"ok"] boolValue],@"旧版备份可直接恢复而无需先开启");
    raw=RawOverrides([NSData dataWithContentsOfFile:a]);
    Check([raw[XGlassNoHighlightsKey] isEqual:@NO] && [raw[XGlassHighlightsSettingKey] isEqual:@YES] && [[NSDictionary dictionaryWithContentsOfFile:prefPath][@"LiquidGlassTabBarHighlightsEnabled"] isEqual:@YES],@"直接恢复不撤销旧版从未管理过的手动高亮配置");
    NSString *c=[directory stringByAppendingPathComponent:@"app.featureswitches.4.account_C-76543"];
    [Fixture(@"account_C-76543",NO) writeToFile:c atomically:YES];
    currentPrefs=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];currentPrefs[@"currentAccountID"]=@"account_C-76543";[currentPrefs removeObjectForKey:@"LiquidGlassTabBarHighlightsEnabled"];[currentPrefs removeObjectForKey:@"T1LiquidGlassRedesignPersistedGate"];[currentPrefs writeToFile:prefPath atomically:YES];
    Check([XGlassSetEnabled(root,@"account_C-76543",YES)[@"ok"] boolValue],@"本地偏好原本不存在时可开启");
    Check([[NSDictionary dictionaryWithContentsOfFile:prefPath][@"LiquidGlassTabBarHighlightsEnabled"] isEqual:@YES],@"新增本地布尔高亮键");
    Check([XGlassRestoreOriginal(root,@"account_C-76543")[@"ok"] boolValue],@"恢复原本不存在的本地偏好");
    Check(![NSDictionary dictionaryWithContentsOfFile:prefPath][@"LiquidGlassTabBarHighlightsEnabled"] && ![NSDictionary dictionaryWithContentsOfFile:prefPath][@"T1LiquidGlassRedesignPersistedGate"],@"恢复删除工具新增的两个本地键");
    currentPrefs=[[NSDictionary dictionaryWithContentsOfFile:prefPath] mutableCopy];currentPrefs[@"currentAccountID"]=@"account_A-12345";currentPrefs[@"LiquidGlassTabBarHighlightsEnabled"]=@"true";[currentPrefs writeToFile:prefPath atomically:YES];
    NSData *invalidPreferences=[NSData dataWithContentsOfFile:prefPath],*unchangedArchive=[NSData dataWithContentsOfFile:a];
    Check(![XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"拒绝字符串型本地高亮设置");
    Check([invalidPreferences isEqual:[NSData dataWithContentsOfFile:prefPath]] && [unchangedArchive isEqual:[NSData dataWithContentsOfFile:a]],@"类型异常时不写任一目标文件");
    currentPrefs[@"LiquidGlassTabBarHighlightsEnabled"]=@YES;[currentPrefs writeToFile:prefPath atomically:YES];
    NSData *validBaseline=[NSData dataWithContentsOfFile:aBaseline],*validPreferences=[NSData dataWithContentsOfFile:prefPath];
    NSData *corrupt=[@"corrupt backup" dataUsingEncoding:NSUTF8StringEncoding];[corrupt writeToFile:aBaseline atomically:YES];
    Check(![XGlassSetEnabled(root,@"account_A-12345",YES)[@"ok"] boolValue],@"备份损坏时停止而不覆盖原记录");
    Check([corrupt isEqual:[NSData dataWithContentsOfFile:aBaseline]] && [validPreferences isEqual:[NSData dataWithContentsOfFile:prefPath]] && [unchangedArchive isEqual:[NSData dataWithContentsOfFile:a]],@"损坏备份与目标文件均保持原样");
    [validBaseline writeToFile:aBaseline atomically:YES];
    Check([original isEqual:[NSData dataWithContentsOfFile:userBackup]],@"保留用户已有的 se2highlightbak 原始备份");
    Check(![XGlassSetEnabled(root,@"../other",YES)[@"ok"] boolValue],@"拒绝路径型账号");
    for(NSString *invalid in @[
        @"/private/var/mobile/Containers/Data/Application/not-a-uuid",
        @"/private/var/mobile/Containers/Data/Application/12345678-1234-4234-8234-123456789ABC/../other",
        @"/private/var/mobile/Containers/Data/Application/12345678-1234-4234-8234-123456789ABC/Documents",
        @"/tmp/12345678-1234-4234-8234-123456789ABC"
    ])Check([XGlassInspect(invalid)[@"message"] isEqual:@"X 数据容器路径无效"],@"继续拒绝容器外路径与路径跳转");
    [fs removeItemAtPath:root error:NULL];
    if(argc==2){NSData *real=[NSData dataWithContentsOfFile:[NSString stringWithUTF8String:argv[1]]];Check([XFeatureArchive patchData:real enabled:YES error:&error]!=nil,@"真实归档结构交叉检查");}
    printf("XFileTests: %lu checks passed (glass + highlights / account isolation / legacy backups / paired rollback)\n",(unsigned long)checkCount);
}return 0;}
