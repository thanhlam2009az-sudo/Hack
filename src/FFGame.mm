#import "FFGame.h"
#import "FFConfig.h"
#import "FFLog.h"
#import "FFMath.h"
#import <UIKit/UIKit.h>
#import <dlfcn.h>

// ───────────────────────── il2cpp API (nạp động) ─────────────────────────
typedef void Il2CppObject;
typedef void Il2CppClass;
typedef void Il2CppDomain;
typedef void Il2CppImage;
typedef void Il2CppMethod;
typedef void Il2CppField;
typedef void Il2CppProperty;
typedef void Il2CppException;

static Il2CppDomain *(*u_domain_get)(void);
static size_t        (*u_domain_get_assemblies)(Il2CppDomain *, size_t *);
static Il2CppImage  *(*u_assembly_get_image)(void *);
static Il2CppClass  *(*u_class_from_name)(Il2CppImage *, const char *, const char *);
static Il2CppMethod *(*u_class_get_method_from_name)(Il2CppClass *, const char *, int);
static Il2CppObject *(*u_runtime_invoke)(Il2CppMethod *, void *, void **, Il2CppException **);
static Il2CppField  *(*u_class_get_field_from_name)(Il2CppClass *, const char *);
static size_t        (*u_field_get_offset)(Il2CppField *);
static void          (*u_field_static_get_value)(Il2CppField *, void *);
static void          (*u_field_get_value)(Il2CppObject *, Il2CppField *, void *);
static Il2CppObject *(*u_object_unbox)(Il2CppObject *);
static Il2CppClass  *(*u_object_get_class)(Il2CppObject *);
static Il2CppClass  *(*u_class_get_parent)(Il2CppClass *);
static const char   *(*u_class_get_name)(Il2CppClass *);
static Il2CppProperty *(*u_class_get_property_from_name)(Il2CppClass *, const char *);
static Il2CppMethod *(*u_property_get_get_method)(Il2CppProperty *);
static void          (*u_thread_attach)(Il2CppDomain *);

static void *FFSym(void *h, const char *name) {
    void *p = h ? dlsym(h, name) : NULL;
    if (!p) p = dlsym(RTLD_DEFAULT, name);
    return p;
}

static BOOL FFLoadIl2Cpp(void) {
    static BOOL tried = NO, ok = NO;
    if (tried) return ok;
    tried = YES;

    void *h = dlopen("UnityFramework", RTLD_NOW | RTLD_GLOBAL);
    if (!h) h = dlopen("@rpath/UnityFramework.framework/UnityFramework", RTLD_NOW | RTLD_GLOBAL);
    if (!h) h = dlopen("libil2cpp.dylib", RTLD_NOW | RTLD_GLOBAL);
    if (!h) h = RTLD_DEFAULT;

    u_domain_get                     = (Il2CppDomain *(*)(void))FFSym(h, "il2cpp_domain_get");
    u_domain_get_assemblies          = (size_t (*)(Il2CppDomain *, size_t *))FFSym(h, "il2cpp_domain_get_assemblies");
    u_assembly_get_image             = (Il2CppImage *(*)(void *))FFSym(h, "il2cpp_assembly_get_image");
    u_class_from_name                = (Il2CppClass *(*)(Il2CppImage *, const char *, const char *))FFSym(h, "il2cpp_class_from_name");
    u_class_get_method_from_name     = (Il2CppMethod *(*)(Il2CppClass *, const char *, int))FFSym(h, "il2cpp_class_get_method_from_name");
    u_runtime_invoke                 = (Il2CppObject *(*)(Il2CppMethod *, void *, void **, Il2CppException **))FFSym(h, "il2cpp_runtime_invoke");
    u_class_get_field_from_name      = (Il2CppField *(*)(Il2CppClass *, const char *))FFSym(h, "il2cpp_class_get_field_from_name");
    u_field_get_offset               = (size_t (*)(Il2CppField *))FFSym(h, "il2cpp_field_get_offset");
    u_field_static_get_value         = (void (*)(Il2CppField *, void *))FFSym(h, "il2cpp_field_static_get_value");
    u_field_get_value                = (void (*)(Il2CppObject *, Il2CppField *, void *))FFSym(h, "il2cpp_field_get_value");
    u_object_unbox                   = (Il2CppObject *(*)(Il2CppObject *))FFSym(h, "il2cpp_object_unbox");
    u_object_get_class               = (Il2CppClass *(*)(Il2CppObject *))FFSym(h, "il2cpp_object_get_class");
    u_class_get_parent               = (Il2CppClass *(*)(Il2CppClass *))FFSym(h, "il2cpp_class_get_parent");
    u_class_get_name                 = (const char *(*)(Il2CppClass *))FFSym(h, "il2cpp_class_get_name");
    u_class_get_property_from_name   = (Il2CppProperty *(*)(Il2CppClass *, const char *))FFSym(h, "il2cpp_class_get_property_from_name");
    u_property_get_get_method        = (Il2CppMethod *(*)(Il2CppProperty *))FFSym(h, "il2cpp_property_get_get_method");
    u_thread_attach                  = (void (*)(Il2CppDomain *))FFSym(h, "il2cpp_thread_attach");

    ok = (u_domain_get && u_class_from_name && u_runtime_invoke && u_object_get_class);
    FFLOG(@"il2cpp: %@", ok ? @"nạp OK" : @"KHÔNG nạp được (thiếu symbol)");
    return ok;
}

// ───────────────────────── retry guard cho invoke ─────────────────────────
static BOOL FFPlausible(FFVec3 v) {
    return (fabsf(v.x) < 1e6f && fabsf(v.y) < 1e6f && fabsf(v.z) < 1e6f);
}

@implementation FFPlayer
@end

@interface FFGame () {
    Il2CppImage    **_images;
    size_t          _imageCount;
    Il2CppClass    *_playerManagerClass;
    Il2CppClass    *_cameraClass;
    Il2CppClass    *_screenClass;
    Il2CppClass    *_transformClass;
    Il2CppClass    *_componentClass;

    Il2CppMethod   *_m_getTransform;
    Il2CppMethod   *_m_getPosition;
    Il2CppMethod   *_m_getRotation;
    Il2CppMethod   *_m_setRotation;
    Il2CppMethod   *_m_cameraMain;
    Il2CppMethod   *_m_worldToScreen;
    Il2CppMethod   *_m_screenW;
    Il2CppMethod   *_m_screenH;
    Il2CppMethod   *_m_localPlayer;

    Il2CppField    *_f_playerList;
    Il2CppMethod   *_m_playerList;

    NSMutableArray<FFPlayer *> *_players;
    NSRecursiveLock *_lock;
    BOOL _ready;
}
@end

@implementation FFGame

+ (instancetype)shared {
    static FFGame *g;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ g = [[FFGame alloc] init]; });
    return g;
}

- (instancetype)init {
    if ((self = [super init])) {
        _players = [NSMutableArray array];
        _lock = [NSRecursiveLock new];
    }
    return self;
}

- (BOOL)ready { return _ready; }

#pragma mark - khám phá class / method

- (Il2CppClass *)classNamed:(NSString *)name {
    if (!_images || !_imageCount) return NULL;
    const char *n = name.UTF8String;
    for (size_t i = 0; i < _imageCount; i++) {
        Il2CppClass *k = u_class_from_name(_images[i], "", n);
        if (!k) k = u_class_from_name(_images[i], "Assembly-CSharp", n);
        if (!k) k = u_class_from_name(_images[i], "UnityEngine", n);
        if (!k) k = u_class_from_name(_images[i], "UnityEngine.CoreModule", n);
        if (k) return k;
    }
    return NULL;
}

- (Il2CppClass *)classNamedAny:(NSArray<NSString *> *)names {
    for (NSString *n in names) {
        Il2CppClass *k = [self classNamed:n];
        if (k) return k;
    }
    return NULL;
}

- (Il2CppMethod *)methodIn:(Il2CppClass *)k names:(NSArray<NSString *> *)names argc:(int)argc {
    if (!k) return NULL;
    for (NSString *n in names) {
        Il2CppMethod *m = u_class_get_method_from_name(k, n.UTF8String, argc);
        if (m) return m;
        if (![n hasPrefix:@"get_"]) {
            NSString *g = [@"get_" stringByAppendingString:n];
            m = u_class_get_method_from_name(k, g.UTF8String, argc);
            if (m) return m;
        }
    }
    return NULL;
}

- (Il2CppObject *)invoke:(Il2CppMethod *)m obj:(void *)obj args:(void **)args {
    if (!m || !u_runtime_invoke) return NULL;
    Il2CppException *exc = NULL;
    @try {
        Il2CppObject *r = u_runtime_invoke(m, obj, args, &exc);
        if (exc) { FFLOG(@"invoke: exception"); return NULL; }
        return r;
    } @catch (NSException *e) {
        FFLOG(@"invoke: %@", e.reason);
        return NULL;
    }
}

- (BOOL)floatProp:(void *)obj names:(NSArray<NSString *> *)names out:(float *)out {
    if (!obj) return NO;
    Il2CppClass *k = u_object_get_class(obj);
    Il2CppMethod *m = [self methodIn:k names:names argc:0];
    if (m) {
        Il2CppObject *r = [self invoke:m obj:obj args:NULL];
        if (r) { *out = *(float *)u_object_unbox(r); return YES; }
    }
    for (NSString *n in names) {
        Il2CppField *f = u_class_get_field_from_name(k, n.UTF8String);
        if (!f) continue;
        float v = 0;
        u_field_get_value(obj, f, &v);
        *out = v;
        return YES;
    }
    return NO;
}

- (BOOL)boolProp:(void *)obj names:(NSArray<NSString *> *)names out:(BOOL *)out {
    float f = 0;
    if ([self floatProp:obj names:names out:&f]) { *out = (f != 0); return YES; }
    return NO;
}

- (NSString *)stringProp:(void *)obj names:(NSArray<NSString *> *)names {
    if (!obj) return nil;
    Il2CppClass *k = u_object_get_class(obj);
    Il2CppMethod *m = [self methodIn:k names:names argc:0];
    if (m) {
        Il2CppObject *r = [self invoke:m obj:obj args:NULL];
        if (r) {
            // Il2CppString: obj header 0x10, length int32 0x10, utf16 chars 0x14
            int len = *(int *)((char *)r + 0x10);
            if (len > 0 && len < 4096) {
                uint16_t *chars = (uint16_t *)((char *)r + 0x14);
                NSString *s = [[NSString alloc] initWithCharacters:chars length:(NSUInteger)len];
                return [s copy];
            }
        }
    }
    for (NSString *n in names) {
        Il2CppField *f = u_class_get_field_from_name(k, n.UTF8String);
        if (!f) continue;
        void *str = NULL;
        u_field_get_value(obj, f, &str);
        if (!str) return nil;
        int len = *(int *)((char *)str + 0x10);
        if (len > 0 && len < 4096) {
            uint16_t *chars = (uint16_t *)((char *)str + 0x14);
            return [[NSString alloc] initWithCharacters:chars length:(NSUInteger)len];
        }
    }
    return nil;
}

#pragma mark - danh sách player

- (void *)transformOf:(void *)obj {
    if (!obj || !_m_getTransform) return NULL;
    Il2CppObject *t = [self invoke:_m_getTransform obj:obj args:NULL];
    return t;
}

- (BOOL)vectorOf:(void *)obj method:(Il2CppMethod *)m out:(FFVec3 *)out {
    if (!obj || !m) return NO;
    Il2CppObject *r = [self invoke:m obj:obj args:NULL];
    if (!r) return NO;
    FFVec3 *p = (FFVec3 *)u_object_unbox(r);
    if (!p || !FFPlausible(*p)) return NO;
    *out = *p;
    return YES;
}

- (void *)positionObjectOf:(void *)player out:(FFVec3 *)out {
    if (!player) return NULL;
    Il2CppObject *tr = [self invoke:_m_getTransform obj:player args:NULL];
    if (!tr) return NULL;
    if ([self vectorOf:tr method:_m_getPosition out:out]) return tr;
    // fallback: đọc offset phổ biến nếu invoke fail
    const size_t cand[] = { 0x38, 0x44, 0x90, 0xB0 };
    for (int i = 0; i < 4; i++) {
        FFVec3 v = *(FFVec3 *)((char *)tr + cand[i]);
        if (FFPlausible(v) && ff_len(v) > 0.01f) { *out = v; return tr; }
    }
    return tr;
}

// List<T> hoặc T[] → mảng object
- (NSArray<NSValue *> *)objectsIn:(void *)container {
    if (!container) return @[];
    char *c = (char *)container;
    void *items = *(void **)(c + OFF_LIST_ITEMS);
    int size = *(int *)(c + OFF_LIST_SIZE);
    NSMutableArray *out = [NSMutableArray array];

    if (items && size > 0 && size < 20000) {          // List<T>
        char *data = (char *)items + OFF_ARRAY_DATA;
        for (int i = 0; i < size; i++) {
            void *o = *(void **)(data + i * sizeof(void *));
            if (o) [out addObject:[NSValue valueWithPointer:o]];
        }
        return out;
    }
    // thử coi là Il2CppArray
    int len = *(int *)(c + 0x18);
    if (len > 0 && len < 20000) {
        char *data = c + OFF_ARRAY_DATA;
        for (int i = 0; i < len; i++) {
            void *o = *(void **)(data + i * sizeof(void *));
            if (o) [out addObject:[NSValue valueWithPointer:o]];
        }
    }
    return out;
}

- (void *)fetchPlayerList {
    if (!_playerManagerClass) return NULL;

    if (_f_playerList) {
        void *v = NULL;
        u_field_static_get_value(_f_playerList, &v);
        if (v) return v;
    }
    if (_m_playerList) {
        Il2CppObject *r = [self invoke:_m_playerList obj:NULL args:NULL];
        if (r) return r;
    }
    // thử qua instance (singleton)
    Il2CppMethod *inst = [self methodIn:_playerManagerClass
                                  names:@[ @"Instance", @"instance", @"get_Instance", @"get_instance" ]
                                   argc:0];
    if (inst) {
        Il2CppObject *mgr = [self invoke:inst obj:NULL args:NULL];
        if (mgr) {
            for (NSString *n in FF_PLAYER_LIST_NAMES) {
                Il2CppField *f = u_class_get_field_from_name(u_object_get_class(mgr), n.UTF8String);
                if (!f) continue;
                void *v = NULL;
                u_field_get_value(mgr, f, &v);
                if (v) return v;
            }
            for (NSString *n in FF_PLAYER_LIST_NAMES) {
                Il2CppMethod *m = [self methodIn:u_object_get_class(mgr) names:@[ n ] argc:0];
                if (!m) continue;
                Il2CppObject *r = [self invoke:m obj:mgr args:NULL];
                if (r) return r;
            }
        }
    }
    return NULL;
}

- (void *)fetchLocalPlayer {
    if (_m_localPlayer) {
        Il2CppObject *r = [self invoke:_m_localPlayer obj:NULL args:NULL];
        if (r) return r;
    }
    if (!_playerManagerClass) return NULL;
    for (NSString *n in FF_LOCAL_PLAYER_NAMES) {
        Il2CppField *f = u_class_get_field_from_name(_playerManagerClass, n.UTF8String);
        if (!f) continue;
        void *v = NULL;
        u_field_static_get_value(f, &v);
        if (v) return v;
    }
    return NULL;
}

#pragma mark - camera / screen

- (void *)cameraObject {
    if (!_m_cameraMain) return NULL;
    return [self invoke:_m_cameraMain obj:NULL args:NULL];
}

- (CGSize)screenSize {
    if (_m_screenW && _m_screenH) {
        Il2CppObject *w = [self invoke:_m_screenW obj:NULL args:NULL];
        Il2CppObject *h = [self invoke:_m_screenH obj:NULL args:NULL];
        if (w && h) {
            float fw = *(float *)u_object_unbox(w);
            float fh = *(float *)u_object_unbox(h);
            if (fw > 100 && fh > 100) return CGSizeMake(fw, fh);
        }
    }
    CGRect r = [UIScreen mainScreen].bounds;
    CGFloat s = [UIScreen mainScreen].scale;
    return CGSizeMake(r.size.width * s, r.size.height * s);
}

- (FFVec3)cameraPosition {
    void *cam = [self cameraObject];
    if (!cam) return FFV3(0, 0, 0);
    Il2CppObject *tr = [self invoke:_m_getTransform obj:cam args:NULL];
    FFVec3 p = FFV3(0, 0, 0);
    if (tr) [self vectorOf:tr method:_m_getPosition out:&p];
    return p;
}

- (BOOL)cameraRotation:(FFQuat *)out {
    void *cam = [self cameraObject];
    if (!cam || !_m_getRotation) return NO;
    Il2CppObject *tr = [self invoke:_m_getTransform obj:cam args:NULL];
    if (!tr) return NO;
    Il2CppObject *r = [self invoke:_m_getRotation obj:tr args:NULL];
    if (!r) return NO;
    FFQuat *q = (FFQuat *)u_object_unbox(r);
    if (!q) return NO;
    *out = *q;
    return YES;
}

- (BOOL)setCameraRotation:(FFQuat)q {
    void *cam = [self cameraObject];
    if (!cam || !_m_setRotation) return NO;
    Il2CppObject *tr = [self invoke:_m_getTransform obj:cam args:NULL];
    if (!tr) return NO;
    void *args[1] = { &q };
    return [self invoke:_m_setRotation obj:tr args:args] != NULL || YES;
}

- (BOOL)project:(FFVec3)world to:(CGPoint *)out {
    void *cam = [self cameraObject];
    if (!cam || !_m_worldToScreen) return NO;
    FFVec3 arg = world;
    void *args[1] = { &arg };
    Il2CppObject *r = [self invoke:_m_worldToScreen obj:cam args:args];
    if (!r) return NO;
    FFVec3 *v = (FFVec3 *)u_object_unbox(r);
    if (!v || v->z <= 0.01f) return NO;
    CGSize ss = [self screenSize];
    // Unity: gốc toạ độ dưới-trái → đổi sang UIKit (trên-trái)
    *out = CGPointMake(v->x, ss.height - v->y);
    return YES;
}

#pragma mark - prepare / refresh

- (BOOL)prepareWithTimeout:(NSTimeInterval)timeout {
    if (_ready) return YES;
    if (!FFLoadIl2Cpp()) return NO;

    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while ([deadline timeIntervalSinceNow] > 0) {
        Il2CppDomain *d = u_domain_get ? u_domain_get() : NULL;
        if (d) {
            size_t n = 0;
            void **assemblies = u_domain_get_assemblies ? (void **)u_domain_get_assemblies(d, &n) : NULL;
            if (assemblies && n > 0) {
                _images = (Il2CppImage **)calloc(n, sizeof(void *));
                _imageCount = 0;
                for (size_t i = 0; i < n; i++) {
                    Il2CppImage *img = u_assembly_get_image(assemblies[i]);
                    if (img) _images[_imageCount++] = img;
                }
                if (u_thread_attach) u_thread_attach(d);

                _playerManagerClass = [self classNamedAny:FF_PLAYER_MANAGER_CLASSES];
                if (_playerManagerClass) {
                    // field danh sách (static) trước
                    for (NSString *n in FF_PLAYER_LIST_NAMES) {
                        Il2CppField *f = u_class_get_field_from_name(_playerManagerClass, n.UTF8String);
                        if (f) { _f_playerList = f; break; }
                    }
                    if (!_f_playerList) {
                        _m_playerList = [self methodIn:_playerManagerClass
                                                 names:FF_PLAYER_LIST_NAMES argc:0];
                    }
                    _m_localPlayer = [self methodIn:_playerManagerClass
                                               names:FF_LOCAL_PLAYER_NAMES argc:0];
                }

                _componentClass = [self classNamedAny:@[ @"Component", @"Behaviour", @"MonoBehaviour" ]];
                _transformClass = [self classNamedAny:@[ @"Transform", @"RectTransform" ]];
                _cameraClass = [self classNamedAny:@[ @"Camera" ]];
                _screenClass = [self classNamedAny:@[ @"Screen" ]];

                if (_componentClass) {
                    _m_getTransform = [self methodIn:_componentClass names:@[ @"get_transform", @"get_Transform" ] argc:0];
                }
                if (_transformClass) {
                    _m_getPosition = [self methodIn:_transformClass names:@[ @"get_position", @"get_localPosition" ] argc:0];
                    _m_getRotation = [self methodIn:_transformClass names:@[ @"get_rotation", @"get_localRotation" ] argc:0];
                    _m_setRotation = [self methodIn:_transformClass names:@[ @"set_rotation", @"set_localRotation" ] argc:1];
                }
                if (_cameraClass) {
                    _m_cameraMain = [self methodIn:_cameraClass names:@[ @"get_main" ] argc:0];
                    _m_worldToScreen = [self methodIn:_cameraClass names:@[ @"WorldToScreenPoint" ] argc:1];
                }
                if (_screenClass) {
                    _m_screenW = [self methodIn:_screenClass names:@[ @"get_width" ] argc:0];
                    _m_screenH = [self methodIn:_screenClass names:@[ @"get_height" ] argc:0];
                }

                if (_playerManagerClass && _m_getTransform && _m_getPosition && _m_cameraMain) {
                    _ready = YES;
                    FFLOG(@"ready: manager=%s transform=%p cam=%p list=%@",
                          _playerManagerClass ? u_class_get_name(_playerManagerClass) : "?",
                          _m_getTransform, _m_cameraMain,
                          _f_playerList ? @"field" : (_m_playerList ? @"method" : @"none"));
                    return YES;
                }
                if (_images) { free(_images); _images = NULL; _imageCount = 0; }
            }
        }
        usleep(500 * 1000);
    }
    FFLOG(@"prepare: hết thời gian chờ, chưa bám được game");
    return NO;
}

- (void)refresh {
    if (!_ready) return;
    [_lock lock];

    void *list = [self fetchPlayerList];
    NSArray<NSValue *> *objs = [self objectsIn:list];
    void *localHandle = [self fetchLocalPlayer];
    FFVec3 camPos = [self cameraPosition];
    CGSize ss = [self screenSize];

    NSMutableArray<FFPlayer *> *out = [NSMutableArray arrayWithCapacity:objs.count];
    float localTeam = -999;

    for (NSValue *v in objs) {
        void *h = v.pointerValue;
        if (!h) continue;
        @autoreleasepool {
            FFPlayer *p = [FFPlayer new];
            p.handle = h;
            FFVec3 feet = FFV3(0, 0, 0);
            [self positionObjectOf:h out:&feet];
            p.feet = feet;
            p.head = FFV3(feet.x, feet.y + 1.72f, feet.z);   // ước lượng chiều cao, chỉnh ở đây nếu cần

            float hp = 100.0f, team = 0;
            [self floatProp:h names:FF_HEALTH_NAMES out:&hp];
            if (![self floatProp:h names:FF_TEAM_NAMES out:&team]) team = 0;
            p.health = hp;
            p.team = (int)team;
            p.isLocal = (localHandle && h == localHandle);
            BOOL dead = NO;
            if ([self boolProp:h names:FF_DEAD_NAMES out:&dead]) p.isDead = dead;
            if (!p.isLocal && p.isDead && hp > 1) p.isDead = NO;   // nhiều game để IsDead=1 khi chưa spawn
            p.name = [self stringProp:h names:FF_NAME_NAMES] ?: @"";
            if (p.isLocal) localTeam = team;

            FFVec3 d = ff_sub(p.feet, camPos);
            p.distance = ff_len(d);

            CGPoint sf = CGPointZero, sh = CGPointZero;
            p.onScreen = [self project:p.feet to:&sf] && [self project:p.head to:&sh];
            if (p.onScreen) {
                p.screenFeet = sf;
                p.screenHead = sh;
                CGRect scr = CGRectMake(0, 0, ss.width, ss.height);
                if (!CGRectContainsPoint(scr, sf) && !CGRectContainsPoint(scr, sh)) p.onScreen = NO;
            }
            [out addObject:p];
        }
    }

    // gán cờ đồng đội sau khi biết team của mình
    if (localTeam != -999) {
        for (FFPlayer *p in out) {
            if (!p.isLocal && p.team == (int)localTeam) p.isLocal = NO; // vẫn giữ, lọc ở ESP
        }
    }

    [_players setArray:out];
    [_lock unlock];
}

- (NSArray<FFPlayer *> *)players {
    [_lock lock];
    NSArray *copy = [_players copy];
    [_lock unlock];
    return copy;
}

- (FFPlayer *)localPlayer {
    for (FFPlayer *p in [self players]) if (p.isLocal) return p;
    return nil;
}

@end
