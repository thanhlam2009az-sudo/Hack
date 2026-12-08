// FFOffsets.h — BẢNG OFFSET THEO TỪNG BẢN GAME
//
// ⚠️ Đây là chỗ duy nhất bạn phải sửa khi FF ra bản mới (ESP/aim không cần offset).
// Để 0 = "chưa cấu hình" → module patch tự bỏ qua, không làm app crash.
//
// Cách tìm (tóm tắt, chi tiết ở docs/offsets.md):
//   1. Jailbreak: dùng IGG / GameGem, hoặc lldb attach + image list để lấy slide.
//   2. Tìm giá trị float recoil (ví dụ 1.0 hoặc 0.35) → lọc dần tới khi còn ~1 địa chỉ.
//   3. Địa chỉ tìm được đổi về dạng: addr - image_base = offset ghi vào đây.
#pragma once

// ---- No recoil: ghi đè đoạn lệnh/float hệ số giật ----
// Ví dụ patched = NOP (arm64: 1F 20 03 D5)
#define OFF_NORECOIL_OFFSET   0x0            // TODO: thay offset thật
#define OFF_NORECOIL_MODULE   "UnityFramework"

// ---- Speed: ghi float hệ số tốc độ ----
#define OFF_SPEED_OFFSET      0x0            // TODO: thay offset thật
#define OFF_SPEED_MODULE      "UnityFramework"
