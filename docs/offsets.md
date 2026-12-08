# Tìm offset khi game update

ESP và AIM **không cần** offset (đọc qua il2cpp API). Chỉ `no_recoil` và `speed` cần.
File cần sửa: `src/FFOffsets.h`.

## 0. Chuẩn bị

- Máy jailbreak (Dopamine/palera1n) + `ssh` vào iPhone.
- `frida` hoặc `lldb` trên máy tính, hoặc app IGG/GameGem trên máy.
- Biết bundle id game (xem `FF_GAME_BUNDLE_IDS` trong `src/FFConfig.h`).

## 1. Lấy image base của module

```bash
# trên iPhone
frida -U -n FreeFire -q -e "
  Process.enumerateModules()
    .filter(m => m.name.indexOf('UnityFramework') >= 0 || m.name.indexOf('FreeFire') >= 0)
    .forEach(m => console.log(m.name, m.base, m.size));
"
```

Ghi lại `base` của đúng module (thường là `UnityFramework`).

## 2. Tìm giá trị cần patch

### Speed
1. Vào trận, di chuyển bình thường.
2. Search float `1.0` (hệ số tốc độ) trong module `UnityFramework` — IGG/GameGem hoặc Frida `Memory.scan`.
3. Đổi sang giá trị khác (ví dụ search tiếp sau khi game tự chỉnh vì buff) để lọc còn 1–5 địa chỉ.
4. Thử ghi `1.15` vào từng địa chỉ → cái nào nhân vật chạy nhanh hơn là đúng.
5. `offset = addr - base`.

### No recoil
1. Bắn liên tục, quan sát giá trị recoil (thường là float nhỏ `0.3`–`1.0`) hoặc dùng chế độ "so sánh mã lệnh".
2. Cách nhanh hơn: tìm hàm giảm recoil trong `Assembly-CSharp` bằng Frida:

```javascript
// liệt kê method có tên chứa "Recoil"
const asm = Process.getModuleByName('UnityFramework');
// dùng il2cpp bridge có sẵn trong frida-il2cpp-bridge:
// Il2Cpp.perform(() => {
//   const klass = Il2Cpp.domain.assembly('Assembly-CSharp').image.class('Weapon');
//   klass.methods.forEach(m => { if (/recoil/i.test(m.name)) console.log(m.name, m.relativeVirtualAddress); });
// });
```

3. Chọn method/field đúng → tính địa chỉ lệnh cần NOP (arm64: `1F 20 03 D5`) hoặc field float cần ghi.
4. `offset = addr - base`.

## 3. Ghi vào FFOffsets.h

```c
#define OFF_NORECOIL_OFFSET   0x1A2B3C4
#define OFF_NORECOIL_MODULE   "UnityFramework"

#define OFF_SPEED_OFFSET      0x2B3C4D5
#define OFF_SPEED_MODULE      "UnityFramework"
```

Build lại → bật công tắc trong panel → log sẽ in:

```
[AS] patch[no_recoil]: BẬT @ 0x... (base 0x... + 0x1a2b3c4)
[AS] patch[speed]: BẬT @ 0x...
```

Nếu log ghi `chưa có offset` hoặc `không tìm thấy module` thì offset/tên module sai.

## 4. Lưu ý an toàn

- Sai offset → có thể crash ngay hoặc crash khi vào trận. Thử trên **acc phụ** trước.
- Ưu tiên patch **field float** hơn patch **mã lệnh**: ít crash hơn, dễ revert hơn.
- Mỗi bản game update, offset gần như luôn đổi → phải tìm lại. Để `0` cho tới khi có offset mới.
