---
name: anti-regression-guardian
description: "Cung cấp quy trình kiểm tra hồi quy, bảo vệ mã nguồn cũ không bị phá hỏng khi thêm tính năng mới, và thực thi kỷ luật chống thoái hóa chất lượng AI. Kích hoạt trước và sau mỗi lần sửa mã nguồn lớn."
---

# Anti-Regression & Code Integrity Guardian Skill

Quy trình bảo vệ chất lượng dự án, triệt tiêu hiện tượng "càng làm càng phá":

## 1. Trước Khi Chạm Vào Code (Pre-Execution Audit)
1. Đọc kỹ quy trình kiểm thử hồi quy tại `docs/studio-skills/04-headless-qa-and-root-cause-debug.md` và `game/tests/test_runner.gd`.
2. Kiểm tra trạng thái Git hiện tại (`git status` / `git diff`). Đảm bảo không có thay đổi dang dở chưa được ghi nhận.
3. Xác định phạm vi ảnh hưởng (Impact Analysis): Đoạn code sắp viết có liên quan đến module nào khác không?

## 2. Trong Quá Trình Sửa Đổi (Surgical Precision)
- Chỉ sửa đúng vị trí cần sửa (Minimal Surgical Edit).
- Tuyệt đối cấm ghi đè (overwrite) toàn bộ file nếu chỉ cần thay thế một vài dòng logic.

## 3. Sau Khi Sửa Đổi (Post-Execution Verification)
1. Chạy linter và typecheck.
2. Chạy lại toàn bộ test suite của các tính năng cũ (Regression Test Suite).
3. Nếu phát hiện tính năng cũ bị gãy ➔ Hoàn tác ngay lập tức (Git Revert) và tìm phương án tiếp cận khác.
