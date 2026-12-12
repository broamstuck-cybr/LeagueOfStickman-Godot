---
name: 2d-game-art-craft
description: "Đồ họa game 2D đẹp, có chiều sâu & chống AI slop (Pixel Art, Hand-Painted, Vector/Spine): cấm hình chữ nhật/tròn tô màu phẳng làm nhân vật hay cảnh nền; ép bảng màu hài hòa, lớp nền Parallax, ánh sáng 2D + Normal Map, hoạt ảnh có trọng lượng và hiệu ứng hạt."
---

# 2D Game Art Craft (Pixel Art · Hand-Painted · 2.5D)

Tiêu chuẩn bắt buộc khi làm game 2D đồ họa đẹp — **tuyệt đối không chấp nhận ô vuông, hình tròn tô màu đơn điệu hay nền trơn thiếu chiều sâu**.

## 1. Luật Chống Hình Khối Phẳng & Màu Trơn 2D
- **Không dùng hình học thô làm đồ họa chính:** Cấm vẽ nhân vật, quái vật, cây cối hay gạch nền bằng `fillRect` / `arc` một màu. Mọi sprite đều phải có đường viền rõ, khối sáng tối (shading), và chi tiết nhận diện.
- **Bảng màu có chủ đích (Color Palette Discipline):**
  - Chọn bảng màu giới hạn hài hòa (16–64 màu cho pixel art; hoặc palette 3–4 tông chủ đạo + 1 màu nhấn cho nhân vật/nguy hiểm).
  - **Hue Shifting (Dịch sắc độ):** Vùng tối hơi ngả lạnh (tím/xanh đậm), vùng sáng hơi ngả ấm (vàng/cam nhạt) — không chỉ pha đen/trắng làm màu bị xỉn.
  - **Tách lớp Foreground / Playable / Background:** Cảnh nền luôn giảm độ tương phản (desaturated/hơi mờ), còn nhân vật, đạn, vật phẩm tương tác phải có độ tương phản cao nhất để nhìn phát thấy ngay.

## 2. Chiều Sâu Không Gian 2D (Parallax, Ánh Sáng & Bóng Đổ)
- **Đa lớp Parallax (tối thiểu 3–5 lớp):** Bầu trời/mây -> núi/công trình xa -> rừng/tường trung cảnh -> mặt sàn chơi -> tiền cảnh (cỏ, xà nhà mờ lướt qua trước camera).
- **Ánh sáng 2D & Normal Map:** Dùng `2D Light` + `Normal Map` cho gạch đá, mặt nước, đèn lồng, phép thuật; thêm `Bloom` nhẹ quanh nguồn sáng và bóng đổ tiếp đất (`drop shadow` / `contact shadow`) dưới chân nhân vật để không bị cảm giác "trôi lơ lửng".
- **Mặt sàn & Tường có biến thể (Auto-Tiling + Props):** Không lặp lại 1 ô gạch y hệt nhau; dùng ít nhất 3–4 biến thể gạch, thêm rêu, vết nứt, thảm cỏ, bụi cây, đèn treo ở các mép góc.

## 3. Hoạt Ảnh & Game Feel 2D Có Trọng Lượng
- **Đủ trạng thái động:** Tối thiểu `Idle` (thở/nhún nhẹ), `Run/Walk`, `Jump/Fall`, `Attack/Action` (có pha chuẩn bị *anticipation*, pha ra đòn *smear frame*, và pha hồi *follow-through*), `Hit/Hurt` (nháy trắng 1–2 khung hình + giật lùi), `Death`.
- **Squash & Stretch + Hạt (Particles):** Co giãn nhẹ khi nhảy/tiếp đất; tung bụi đất khi chạy/dừng, tia lửa/mảnh vỡ khi va chạm, vệt sáng (`trail`) theo đường kiếm hoặc đạn.
- **Pixel-Perfect & Lọc ảnh đúng chuẩn:** Game Pixel Art bắt buộc dùng `Nearest-Neighbor` (`imageSmoothingEnabled = false` / `texture_filter = NEAREST`), không xoay lẻ làm vỡ hạt pixel nếu không có shader hỗ trợ.
