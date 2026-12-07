// 抖音 iOS 个性装扮 / 聊天气泡 本地解锁
// 目标: com.ss.iphone.ugc.Aweme
// 编译: theos (make package)

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <substrate.h>

#define ZKLog(fmt, ...) NSLog(@"[ZakaBubble] " fmt, ##__VA_ARGS__)

#pragma mark - 一、JSON 回包改写

static NSArray *ZKTrueKeys(void) {
    static NSArray *a;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        a = @[@"is_owned", @"owned", @"is_bought", @"bought", @"is_purchased",
              @"purchased", @"is_unlock", @"unlocked", @"is_available", @"available",
              @"is_usable", @"usable", @"is_effective", @"effective", @"can_use",
              @"can_use_bubble", @"can_select", @"has_right", @"has_permission",
              @"is_free", @"is_enable", @"enabled"];
    });
    return a;
}

static NSArray *ZKFalseKeys(void) {
    static NSArray *a;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        a = @[@"need_pay", @"is_lock", @"lock", @"locked", @"is_vip", @"vip_only",
              @"is_vip_only", @"only_vip", @"need_vip", @"is_member_only", @"is_pay",
              @"is_expired", @"expired", @"need_buy", @"is_sold_out", @"is_banned",
              @"is_limited"];
    });
    return a;
}

static NSArray *ZKZeroKeys(void) {
    static NSArray *a;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        a = @[@"pay_type", @"pay_type_v2", @"need_pay_type", @"price_type", @"limit_type"];
    });
    return a;
}

// 只在气泡/装扮相关回包里动手，钱包、支付、账号类接口一概不碰
static NSString *ZKPatchJSON(NSString *json) {
    if (![json isKindOfClass:[NSString class]] || json.length == 0) return json;
    if (json.length > 2 * 1024 * 1024) return json;
    if ([json rangeOfString:@"bubble"].location == NSNotFound &&
        [json rangeOfString:@"Bubble"].location == NSNotFound &&
        [json rangeOfString:@"decoration"].location == NSNotFound &&
        [json rangeOfString:@"Decoration"].location == NSNotFound) {
        return json;
    }

    NSMutableString *s = [json mutableCopy];
    NSRegularExpressionOptions opts = 0;

    for (NSString *k in ZKTrueKeys()) {
        NSString *pat = [NSString stringWithFormat:@"(\"%@\"\\s*:\\s*)(true|false|1|0)",
                         [NSRegularExpression escapedPatternForString:k]];
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pat
                                                                           options:opts
                                                                             error:nil];
        [re replaceMatchesInString:s
                           options:0
                             range:NSMakeRange(0, s.length)
                      withTemplate:@"$1true"];
    }
    for (NSString *k in ZKFalseKeys()) {
        NSString *pat = [NSString stringWithFormat:@"(\"%@\"\\s*:\\s*)(true|false|1|0)",
                         [NSRegularExpression escapedPatternForString:k]];
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pat
                                                                           options:opts
                                                                             error:nil];
        [re replaceMatchesInString:s
                           options:0
                             range:NSMakeRange(0, s.length)
                      withTemplate:@"$1false"];
    }
    for (NSString *k in ZKZeroKeys()) {
        NSString *pat = [NSString stringWithFormat:@"(\"%@\"\\s*:\\s*)(true|false|1|0)",
                         [NSRegularExpression escapedPatternForString:k]];
        NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:pat
                                                                           options:opts
                                                                             error:nil];
        [re replaceMatchesInString:s
                           options:0
                             range:NSMakeRange(0, s.length)
                      withTemplate:@"$10"];
    }
    return s;
}

static NSData *ZKPatchData(NSData *data) {
    if (![data isKindOfClass:[NSData class]] || data.length == 0) return data;
    NSString *s = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (!s) return data;
    NSString *p = ZKPatchJSON(s);
    if ([p isEqualToString:s]) return data;
    return [p dataUsingEncoding:NSUTF8StringEncoding];
}

%hook NSJSONSerialization

+ (id)JSONObjectWithData:(NSData *)data options:(NSJSONReadingOptions)opt error:(NSError **)error {
    return %orig(ZKPatchData(data), opt, error);
}

+ (id)JSONObjectWithStream:(NSInputStream *)stream
                   options:(NSJSONReadingOptions)opt
                     error:(NSError **)error {
    return %orig(stream, opt, error);
}

%end

#pragma mark - 二、模型层:气泡相关类的布尔判定一律放行

static BOOL ZKYes(id self, SEL _cmd) { return YES; }
static BOOL ZKNo(id self, SEL _cmd) { return NO; }

static void ZKScanAndHookClasses(void) {
    int count = objc_getClassList(NULL, 0);
    if (count <= 0) return;
    Class *classes = (Class *)malloc(sizeof(Class) * count);
    if (!classes) return;
    count = objc_getClassList(classes, count);

    int hooked = 0;
    for (int i = 0; i < count && hooked < 500; i++) {
        Class c = classes[i];
        const char *name = class_getName(c);
        if (!name || !*name) continue;
        NSString *low = [[NSString stringWithUTF8String:name] lowercaseString];
        if ([low rangeOfString:@"bubble"].location == NSNotFound &&
            [low rangeOfString:@"decoration"].location == NSNotFound &&
            [low rangeOfString:@"dress"].location == NSNotFound) {
            continue;
        }

        unsigned int mcount = 0;
        Method *methods = class_copyMethodList(c, &mcount);
        if (!methods) continue;
        for (unsigned int j = 0; j < mcount; j++) {
            Method m = methods[j];
            const char *tn = method_getTypeEncoding(m);
            if (!tn || tn[0] != 'B') continue;          // 只处理返回 BOOL
            if (method_getNumberOfArguments(m) != 2) continue;  // 无参 getter

            SEL sel = method_getName(m);
            NSString *sn = [NSStringFromSelector(sel) lowercaseString];
            BOOL neg = [sn rangeOfString:@"lock"].location != NSNotFound ||
                       [sn rangeOfString:@"ban"].location != NSNotFound ||
                       [sn rangeOfString:@"disable"].location != NSNotFound ||
                       [sn rangeOfString:@"expire"].location != NSNotFound ||
                       [sn rangeOfString:@"invalid"].location != NSNotFound;
            BOOL pos = [sn hasPrefix:@"is"] || [sn hasPrefix:@"has"] ||
                       [sn hasPrefix:@"can"] || [sn hasPrefix:@"check"] ||
                       [sn hasPrefix:@"should"] || [sn hasPrefix:@"enable"];
            if (!neg && !pos) continue;

            MSHookMessageEx(c, sel, (IMP)(neg ? ZKNo : ZKYes), NULL);
            hooked++;
        }
        free(methods);
    }
    free(classes);
    ZKLog(@"class scan done, hooked=%d", hooked);
}

#pragma mark - 三、本地缓存:NSUserDefaults 里的拥有状态

%hook NSUserDefaults

- (void)setBool:(BOOL)value forKey:(NSString *)defaultName {
    NSString *k = [defaultName lowercaseString];
    BOOL rel = [k rangeOfString:@"bubble"].location != NSNotFound ||
               [k rangeOfString:@"decoration"].location != NSNotFound ||
               [k rangeOfString:@"own"].location != NSNotFound ||
               [k rangeOfString:@"purchased"].location != NSNotFound;
    if (rel && !value) value = YES;
    %orig(value, defaultName);
}

- (BOOL)boolForKey:(NSString *)defaultName {
    NSString *k = [defaultName lowercaseString];
    BOOL rel = [k rangeOfString:@"bubble"].location != NSNotFound ||
               [k rangeOfString:@"decoration"].location != NSNotFound;
    if (rel && !%orig) return YES;
    return %orig;
}

%end

#pragma mark - 四、启动

%ctor {
    @autoreleasepool {
        ZKLog(@"injected v1.0.0");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                       dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            ZKScanAndHookClasses();
        });
    }
}
