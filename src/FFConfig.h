// FFConfig.h — hằng số cấu hình chung
// Đổi tên dylib thành thứ vô hại thì nhớ sửa FF_SELF_IMAGE cho khớp.
#pragma once

#import <Foundation/Foundation.h>

#define FF_VERSION      @"1.4.0"
#define FF_BUILD        @"2026-12-09"

// Tên image của chính dylib này — dùng để tự lọc khỏi _dyld_image_*,
// tránh anticheat đọc danh sách image và thấy tên lạ.
#define FF_SELF_IMAGE   "AudioSessionFix.dylib"

// Chỉ chạy trong game, inject nhầm app khác thì im lặng không làm gì.
#define FF_GAME_BUNDLE_IDS @[ @"com.dts.freefireth",      /* FF global / VN (App Store) */ \
                              @"com.dts.freefiremax",     /* FF Max */                    \
                              @"com.garena.game.kgvn",    /* FF VN bản Garena */          \
                              @"com.garena.game.ffvn",    /* FF VN (bản cũ) */            \
                              @"com.garena.game.ffsea",   /* FF SEA */                    \
                              @"com.garena.game.ff" ]

// Tên class quản lý player — thử lần lượt, cái nào có thì dùng.
#define FF_PLAYER_MANAGER_CLASSES @[ @"PlayerManager", @"GameManager", @"MatchManager", \
                                     @"PlayerController", @"CPlayerManager", @"GamePlay" ]

// Tên field/method chứa danh sách player.
#define FF_PLAYER_LIST_NAMES @[ @"AllPlayers", @"allPlayers", @"Players", @"players", \
                                @"playerList", @"PlayerList", @"m_Players", @"listPlayer", \
                                @"GetAllPlayers", @"get_AllPlayers", @"get_Players", @"get_PlayerList" ]

// Field/method lấy local player.
#define FF_LOCAL_PLAYER_NAMES @[ @"LocalPlayer", @"localPlayer", @"MyPlayer", @"MainPlayer", \
                                 @"get_LocalPlayer", @"get_LocalMainPlayer", @"get_MyPlayer" ]

// Thuộc tính phụ của player (thử lần lượt, không có thì bỏ qua).
#define FF_HEALTH_NAMES  @[ @"Health", @"HP", @"CurHP", @"Hp", @"get_Health", @"get_HP", @"get_CurHP" ]
#define FF_TEAM_NAMES    @[ @"Team", @"TeamID", @"TeamId", @"team", @"get_Team", @"get_TeamID" ]
#define FF_NAME_NAMES    @[ @"PlayerName", @"Name", @"NickName", @"UserName", @"get_PlayerName", @"get_Name", @"get_NickName" ]
#define FF_DEAD_NAMES    @[ @"IsDead", @"isDead", @"IsDie", @"isDie", @"Dead", @"get_IsDead" ]

// Layout chuẩn của List<T> / Il2CppArray trong il2cpp (64-bit). Hầu như không đổi.
#define OFF_LIST_ITEMS  0x10
#define OFF_LIST_SIZE   0x18
#define OFF_ARRAY_DATA  0x20

// Cấu hình mặc định — ESP bật, aim tắt (bật tay trong menu).
#define FF_DEF_ESP          1
#define FF_DEF_AIM          0
#define FF_DEF_AIM_FOV      180.0f
#define FF_DEF_AIM_SMOOTH   10.0f
#define FF_DEF_AIM_BONE     1

// Màu ESP
#define FF_COLOR_ENEMY      [UIColor colorWithRed:1.00 green:0.24 blue:0.32 alpha:0.95]
#define FF_COLOR_TEAM       [UIColor colorWithRed:0.30 green:0.85 blue:0.45 alpha:0.95]
#define FF_COLOR_LOCAL      [UIColor colorWithRed:0.30 green:0.70 blue:1.00 alpha:0.95]
#define FF_COLOR_ACCENT     [UIColor colorWithRed:0.35 green:0.85 blue:0.60 alpha:1.00]
