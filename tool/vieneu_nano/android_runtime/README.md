# Nano ONNX core — chuẩn bị tích hợp Android

Đây là port cô lập của lõi Kotlin ở `BachDaThan/vinext-voice` revision `56f596a97958c1b05ca6f55a3862470a543de042`, giấy phép MIT ở tệp đi kèm. Nó bao gồm xử lý graph ONNX và vòng lặp 16/8 bước; build/test JVM dùng ONNX Runtime CPU. Xem [CI upstream đã chạy mô hình thật và so với Python](https://github.com/BachDaThan/vinext-voice/actions/runs/51369682718); kết quả upstream **không** chứng minh port In4Up, model hiện tại hay Android APK của In4Up đã chạy.

Hiện là **mã chuẩn bị ngoài app**, chưa được Gradle Android đóng gói, chưa nối model installer/G2P/Flutter/routing/voice và không thể chọn Nano trong beta. Chưa thực hiện synth thật với model; test trong thư mục này dùng graph giả. Không chứa hoặc tải trọng số/giọng. Turbo không bị thay đổi. `MODEL-REFERENCE.md` là metadata nguồn chính chủ, không phải kiểm checksum tệp thực tế.

Chạy `gradle -p tool/vieneu_nano/android_runtime test` với JDK 17, Gradle 8.9 và truy cập Maven Central. Trước khi đưa vào app cần xử lý tương thích ORT Android và đóng gói ABI, cấp model có consent, kết nối phonemizer, catalog Adam, lifecycle/background, cache key và kiểm cả luồng tổng hợp; đánh giá kết quả/RTF trên Android trong beta chung.
