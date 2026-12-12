---
name: clean-logic-core
description: "Cung cấp tiêu chuẩn lập trình logic mạnh mẽ, zero-defect, kiến trúc sạch (Clean Architecture), typing chặt chẽ và phòng vệ lỗi tối đa. Kích hoạt khi viết mã nguồn, tối ưu thuật toán hoặc refactor logic phức tạp."
---

# Clean Logic & High-Accuracy Coding Skill

Nguyên tắc vàng của Khối Kỹ Thuật Game Studio:

## 1. Zero-Defect Typing & Strictness
- Tuyệt đối không dùng `any` bừa bãi trong TypeScript hoặc bỏ quên type annotation trong Python.
- Mọi hàm phải có kiểu dữ liệu đầu vào và đầu ra rõ ràng.

## 2. Phòng vệ Lỗi Tối Đa (Defensive Programming)
- Kiểm tra dữ liệu đầu vào (`null/undefined/empty check`) ngay tại đầu hàm (Early Return Pattern).
- Luôn bọc các tác vụ I/O, Network hoặc Async bằng `try...catch` có thông báo lỗi cụ thể, không bao giờ nuốt lỗi âm thầm.

## 3. Tính Toàn Vẹn Của Logic (Zero Regression)
- Không bao giờ sửa đổi hàm đang chạy ổn định của module khác mà không có kiểm thử liên đới.
- Viết test case cho các trường hợp biên (Edge Cases: mảng rỗng, chuỗi quá dài, số âm, kết nối chập chờn).
