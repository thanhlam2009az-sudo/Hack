# AudioSessionFix — menu FFVN cho iOS

Menu nổi (overlay) chạy trong Free Fire / FFVN: ESP, aimbot, patch bộ nhớ, kèm lớp chống phát hiện
(giấu jailbreak, debugger, dylib, chuỗi quét). Toàn bộ là tweak Theos — build ra `.dylib` + `.deb`.

> Tên `AudioSessionFix` là tên vô hại để trong danh sách dylib không ai để ý.
> Đổi tên file thì **nhớ sửa `FF_SELF_IMAGE`** trong `src/FFConfig.h` cho khớp.

---

## 1. Có gì trong này

| Nhóm | Tính năng | Ghi chú |
|---|---|---|
| ESP | Box, tên, thanh máu, khoảng cách, đường nối, skeleton, lọc đồng đội, lọc người đã hạ, giới hạn tầm | Đọc trực tiếp từ il2cpp, không cần offset |
| AIM | Khoá mục tiêu gần tâm nhất trong FOV, chọn điểm ngắm (đầu/ngực/thân), smoothing, chỉ khoá mục tiêu đang hiện | Xoay camera qua `Transform.set_rotation` |
| MISC | No recoil, speed (2 cái này cần offset — xem mục 8), ẩn khi quay màn hình | Offset để 0 = tự bỏ qua |
| Antiban | Giấu file JB, `ptrace`, `sysctl` P_TRACED, `task_for_pid`, `_dyld_image_*`, `strstr` quét chuỗi, `getenv`, `NSFileManager` | Bật tự động ngay khi inject |
| An toàn tay | Giữ nút ⚙ 0.8s = ẩn toàn bộ 10 giây; bật "Ẩn khi quay màn hình" = tự ẩn khi bị record/screenshot | Dùng khi có người nhìn máy |

Menu gồm 2 phần:
- **Nút ⚙** nhỏ, kéo được, nhớ vị trí.
- **Panel** bấm ⚙ để mở: ESP / AIM / MISC, kéo tiêu đề để di chuyển panel, nút `Lưu & áp dụng` / `Mặc định`.

---

## 2. Nói thẳng trước khi bạn build

1. **Phần lớn ban FF là server-side** — thống kê hành vi (sát thương/phút, headshot rate, tốc độ di chuyển,
   vị trí bất thường, K/D nhảy vọt). Dylib này chặn **detection phía client**; nó không làm bạn vô hình với
   server. Muốn sống lâu thì đọc mục 7 và dùng acc phụ khi thử.
2. **ESP và AIM không cần offset** — chạy được ngay sau khi build.
   `No recoil` / `Speed` cần offset đúng theo bản game, để `0` thì module tự bỏ qua (không crash).
3. Máy mình (môi trường soạn code) **không có iOS SDK/Theos** nên chưa compile thử.
   Code viết theo API chuẩn của Theos + substrate; build trên máy bạn hoặc qua GitHub Actions (mục 4).

---

## 3. Yêu cầu

- iPhone iOS **14.0+**, arm64.
- Một trong các đường cài:
  - **Jailbreak** (Dopamine / palera1n rootless hoặc rootful) → cài `.deb`.
  - **TrollStore** (iOS 14–17 tuỳ bản) → inject dylib vào IPA.
  - **ESign / Sideloadly / Feather** → ký IPA có inject dylib (không cần JB).
- Muốn build: macOS + Theos, hoặc Linux + Theos, hoặc chỉ cần GitHub (Actions build hộ).

---

## 4. Build

### Cách A — GitHub Actions (không cần Mac, khuyên dùng)

1. Tạo repo **private**, upload toàn bộ thư mục này lên (nhớ bật file ẩn `.github/workflows/build.yml`).
2. Vào tab **Actions** → workflow `build` → **Run workflow**.
3. Đợi ~3–4 phút → mở run vừa xong → tải artifact **AudioSessionFix**.
4. Trong đó có:
   - `packages/com.audiosession.fix_1.4.0_iphoneos-arm64.deb` (bản rootless)
   - `.theos/obj/.../AudioSessionFix.dylib` ← **file này là thứ bạn inject**

### Cách B — Mac/Linux có Theos

```bash
export THEOS=~/theos
git clone --recursive https://github.com/theos/theos.git $THEOS

cd ffvn-menu
make clean
make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless   # máy JB rootless (Dopamine)
# hoặc bỏ THEOS_PACKAGE_SCHEME=... nếu máy JB rootful (checkra1n cũ)
```

Kết quả:
- `packages/*.deb`
- `.theos/obj/debug/AudioSessionFix.dylib` (hoặc `.theos/obj/AudioSessionFix.dylib` khi FINALPACKAGE=1)

Chỉ cần dylib (không cần deb):

```bash
make clean && make FINALPACKAGE=1
find .theos -name "AudioSessionFix.dylib"
```

### Cách C — Docker (Windows/Linux, không cần Mac)

```bash
docker run -it --rm -v "$PWD":/work ubuntu:22.04 bash
# trong container:
apt update && apt install -y git make curl xz-utils clang-13 lld-13 libssl-dev \
    libplist-dev libxml2-dev pkg-config sudo
# cài Theos theo hướng dẫn: https://theos.dev/docs/installation-linux
cd /work/ffvn-menu && make package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

---

## 5. Cài đặt

### 5.1 Máy đã jailbreak (deb)

```bash
# rootless (Dopamine / palera1n rootless)
scp packages/*.deb root@<ip-iphone>:/var/mobile/
ssh root@<ip-iphone>
dpkg -i /var/mobile/com.audiosession.fix_*.deb
# hoặc: sileo/zebra mở file deb → Install
```

Hoặc copy tay 2 file vào `/var/jb/Library/MobileSubstrate/DynamicLibraries/` (rootless)
hay `/Library/MobileSubstrate/DynamicLibraries/` (rootful):

```
AudioSessionFix.dylib
AudioSessionFix.plist     ← file lọc bundle, phải nằm cạnh dylib
```

Sau đó **respring** (Sileo → Respring, hoặc `sbreload`). Mở game.

### 5.2 Không jailbreak — TrollStore (sạch nhất)

1. Cài **TrollStore** trên máy (theo hướng dẫn của TrollStore, tuỳ iOS).
2. Lấy IPA Free Fire **bản bạn đang dùng** (iMazing/Apple Configurator — file `.ipa` bạn đã tải).
3. Inject dylib vào IPA bằng một trong hai cách:
   - **Azule** / **TrollFools** (trên máy): mở app → chọn FF → Inject → chọn `AudioSessionFix.dylib`.
   - **Máy tính**: dùng `insert_dylib`:
     ```bash
     unzip FreeFire.ipa -d ff
     cp AudioSessionFix.dylib ff/Payload/FreeFire.app/
     insert_dylib --strip-codesig --in-place \
        @executable_path/AudioSessionFix.dylib ff/Payload/FreeFire.app/FreeFire
     cd ff && zip -qr ../FF_patched.ipa Payload
     ```
4. Cài `FF_patched.ipa` bằng TrollStore → mở game.

### 5.3 Không jailbreak — ESign / Sideloadly / Feather

**ESign (trên máy):**
1. Mở ESign → tab Files → chọn IPA FF → **Signature**.
2. Bấm **More settings / 更多设置** → **Inject dylib (注入 dylib)** → chọn `AudioSessionFix.dylib`.
3. Ký bằng cert của bạn → Install.

**Sideloadly (máy tính):**
1. Chọn IPA → **Advanced options** → tick *Inject dylib* → chọn file dylib.
2. Nhập Apple ID → Start. (App free-sign sẽ hết hạn 7 ngày, ký lại là được.)

**Feather:** Import IPA → App settings → `Inject tweaks` → thêm dylib → Sign & Install.

> Lưu ý: bản sideload free-sign chạy ở chế độ sandbox thường, tweak vẫn nạp được nhưng
> một số hàm hệ thống (file JB) bị sandbox chặn sẵn — phần giấu JB khi đó không cần thiết.

---

## 6. Hướng dẫn sử dụng

1. Mở game, vào tới sân (vào trận hoặc phòng tập).
2. Sau vài giây sẽ thấy **nút tròn ⚙** ở mép trái màn hình (mặc định ~6% từ trái, 32% từ trên).
3. **Bấm ⚙** → mở panel.
4. Kéo **tiêu đề panel** để dời panel; kéo **nút ⚙** để đổi chỗ (tự lưu).

### 6.1 Tab ESP

| Mục | Ý nghĩa |
|---|---|
| Bật ESP | Công tắc tổng của ESP |
| Khung (box) | Vẽ box + 4 góc quanh người |
| Tên / Máu / Khoảng cách | Hiện tên, thanh máu dọc bên trái box, số mét |
| Đường nối | Kẻ line từ đáy màn hình tới chân mục tiêu |
| Skeleton | Khung xương ước lượng (đầu–cổ–hông–tay–chân) |
| Bỏ qua đồng đội | Không vẽ đồng đội (khuyên bật) |
| Bỏ qua người đã hạ | Không vẽ người đang bò |
| Giới hạn khoảng cách | 0 = vẽ hết; 150 = chỉ vẽ trong 150 m (đỡ rối mắt, đỡ tốn CPU) |

### 6.2 Tab AIM

| Mục | Ý nghĩa / khuyến nghị |
|---|---|
| Bật aimbot | Bật/tắt |
| Vùng bắt (FOV px) | Bán kính vòng tròn quanh tâm. **Nhỏ = an toàn hơn** (80–150) |
| Độ mượt | 1 = giật tức thì (dễ lộ), **8–14 = giống tay người** |
| Điểm ngắm | Đầu (headshot nhiều → dễ bị soi), Ngực (an toàn nhất), Thân |
| Chỉ khoá mục tiêu trong màn hình | Bật → chỉ khoá khi địch đang hiện; tắt → khoá cả người sau tường (dễ lộ) |

Cách dùng thực tế: bật aim, để FOV ~120, mượt ~10, ngắm ngực. Khi bạn kéo tâm lại gần địch,
aim sẽ hút nốt phần còn lại — cảm giác giống đang tự canh tâm.

### 6.3 Tab MISC

| Mục | Ý nghĩa |
|---|---|
| Ẩn khi quay màn hình | Bật → hễ máy bị record/screenshot là menu + ESP tự ẩn ngay |
| No recoil | Cần offset (mục 8) |
| Speed + hệ số | Cần offset; **1.1–1.2 là mức còn nghe được**, 1.5+ rất dễ bị bắt |
| Lưu & áp dụng | Ghi vào NSUserDefaults + áp patch ngay |
| Mặc định | Reset toàn bộ về cấu hình gốc |

### 6.4 Thao tác nhanh

- **Giữ ⚙ 0.8 giây** → ẩn toàn bộ (menu + ESP) trong 10 giây.
- **Bấm ⚙** → mở/đóng panel.
- Cấu hình được lưu theo máy, mở lại game vẫn còn.

---

## 7. Cấu hình "sống lâu" (khuyến nghị)

Đây là bộ setting mình thấy cân bằng giữa dùng được và ít bị soi:

```
ESP:  box ✔, name ✔, distance ✔, health ✔, skeleton ✘, line ✘, skip team ✔, max dist 150
AIM:  fov 120, smooth 10, bone = Ngực, visible check ✔
MISC: stream guard ✔, no recoil ✔ (nếu có offset), speed ✘ (hoặc 1.1)
```

Nguyên tắc chung (quan trọng hơn mọi cái công tắc):

1. **Đừng headshot 100%** — đó là chỉ số bị soi số 1. Ngắm ngực, để tự nhiên có pha trượt.
2. **Đừng bật speed/no recoil ở acc chính.** Hai cái này là "signature" gửi lên server rõ nhất.
3. **Đừng xoá sạch lobby liên tục** — behavior bất thường (winrate 90%, K/D 8.0) tự nó đã là cờ đỏ.
4. **Đừng dùng aim FOV lớn** — khoá mục tiêu sau lưng/ngoài màn hình là thứ dễ bị replay-review bắt.
5. **Acc phụ trước, acc chính sau.** Tweak này chặn client detection, không chặn server judgement.
6. **Bật "Ẩn khi quay màn hình"** — clip report của đối thủ thường là bằng chứng họ dùng.

---

## 8. Khi game update (offset)

ESP + AIM dùng API il2cpp nên **không phụ thuộc offset**. Chỉ `no_recoil` / `speed` cần offset.
Mở `src/FFOffsets.h`, thay 2 hằng số:

```c
#define OFF_NORECOIL_OFFSET   0x1234567      // offset thật của bản game hiện tại
#define OFF_NORECOIL_MODULE   "UnityFramework"
```

Để `0` = module tự skip (an toàn). Cách tìm offset: xem `docs/offsets.md`.

---

## 9. Không thấy menu / lỗi

| Hiện tượng | Kiểm tra |
|---|---|
| Không có nút ⚙ | Xem log: `idevicesyslog \| grep "\[AS\]"`. Nếu không có dòng `boot ...` → dylib chưa được nạp (sai bundle id, chưa inject, hoặc plist filter không khớp). |
| Có `boot` nhưng không có `sẵn sàng sau N lần thử` | Game chưa dựng xong il2cpp, hoặc tên class khác bản. Log `bỏ cuộc sau 60 lần thử` = cần bổ sung tên class vào `FF_PLAYER_MANAGER_CLASSES` (`src/FFConfig.h`). |
| Menu hiện, ESP trống | Vào trận thật (không phải lobby). Nếu vẫn trống: class player đúng nhưng field danh sách tên khác → thêm tên vào `FF_PLAYER_LIST_NAMES`. |
| ESP có box nhưng lệch | Chiều cao ước lượng 1.72 m trong `FFGame.mm` (`p.head = ... + 1.72f`) — chỉnh theo game. |
| Aim kéo sai hướng | Game dùng camera riêng (không phải `Camera.main`), hoặc trục toạ độ khác — log `ready: manager=... cam=...` để xem có bám đúng camera không. |
| App trắng màn hình / crash khi mở | Gỡ dylib, chạy lại; gửi log `idevicesyslog \| grep "\[AS\]"` để xem dừng ở đâu. |
| Bị ban acc | Xem mục 2 + 7. Ban theo hành vi server-side thì tweak không cứu được. |

Log nằm thêm ở `NSTemporaryDirectory()/AudioSession.log` (tối đa 512KB, tự cắt vòng).

---

## 10. Cấu trúc code

```
Tweak.xm                 entry: chờ app launch → cài antiban → chờ il2cpp → gắn menu
src/FFConfig.h           hằng số: tên dylib, bundle id, tên class/field cần dò
src/FFMath.h             vector/quaternion (look rotation, slerp)
src/FFGame.{h,mm}        cầu nối il2cpp: tìm class, đọc player, world→screen, rotation camera
src/FFESPView / FFESP    overlay vẽ ESP (CADisplayLink 60fps, dữ liệu refresh 20Hz)
src/FFAim.{h,mm}         aimbot (chọn mục tiêu + slerp camera)
src/FFPatches.{h,mm}     engine patch bộ nhớ (byte/float, có lưu bản gốc để revert)
src/FFOffsets.h          ⚠️ offset theo bản game — sửa ở đây khi update
src/FFAC.{h,mm}          antiban: giấu JB/debugger/dylib/string
src/FFMenu.{h,mm}        window overlay + nút nổi + panel điều khiển
src/FFSettings.{h,mm}    lưu/tải cấu hình (NSUserDefaults)
```

---

## 11. FAQ nhanh

**Có cần jailbreak không?** Không bắt buộc — TrollStore hoặc ESign + inject dylib là chạy.

**Có phải bật gì sau khi cài?** Không. Inject xong mở game là có nút ⚙.

**Có tự bật aim không?** Không. Mặc định chỉ ESP bật, aim tắt — bật tay trong panel.

**Có chặn được ban không?** Chặn detection client (JB, debugger, dylib, string scan).
Không chặn được phán đoán server-side → xem mục 7.

**Dùng được cho FF Max / FF SEA không?** Có, plist đã lọc sẵn nhiều bundle id; nếu bundle khác thì thêm vào
`FF_GAME_BUNDLE_IDS` (`src/FFConfig.h`) và `AudioSessionFix.plist`.

**Đổi tên dylib được không?** Được — đổi tên file + sửa `FF_SELF_IMAGE`, và nhớ đổi cả chuỗi trong
`kBadSubstrings` (nếu đổi sang tên khác) để nó tự giấu chính nó.
