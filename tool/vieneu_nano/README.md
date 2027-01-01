# VieNeu Nano — spike host cục bộ (THƯ-46)

Đây là công cụ phát triển để kiểm đường inference chính chủ, **không phải tích hợp Android hay chức năng Nano trong app**. Không tự tải model, không thay Turbo, không commit model/giọng hay file WAV vào Git. Mã tham chiếu là [pnnbao97/VieNeu-TTS](https://github.com/pnnbao97/VieNeu-TTS) revision `63aead5deb7b21c1301c6e4dcd6be1edf19a1bbb` (mã Apache-2.0, xem LICENSE và NOTICE của nguồn); công cụ gọi API đó, không sao chép code. License/revision của model, catalog và các dependency phải được đối chiếu riêng trước phân phối.

1. Chuẩn bị checkout Git **sạch, đúng revision trên**, cài package và các dependency của checkout trong môi trường Python cách ly. Cần `onnxruntime`, `sea-g2p`, `numpy`, `soundfile` và các dependency theo upstream. Công cụ kiểm revision, không tự cài hay tải dependency.
2. Chuẩn bị model cùng revision tương thích từ nguồn đáng tin: `text_encoder.onnx`, `duration_predictor.onnx`, `vector_estimator.onnx`, `codec_decoder.onnx`, `config.json`, `constants.npz`. Đối chiếu license và checksum nguồn **trước** dùng. Những model dùng `constants.json` hay graph chia thành tệp ngoài có thể không tương thích; giữ đủ tệp phụ của graph theo nguồn. Công cụ ghi hash của sáu tệp chính để truy vết, **không xác thực nguồn độc lập**.
3. Ví dụ (đường dẫn riêng, không ghi trong repo):

```bash
python3 tool/vieneu_nano/spike.py --source /path/VieNeu-TTS \
  --model-dir /path/nano-model --output /path/results/nano16.wav \
  --voice Adam --text 'Xin chào các bạn, đây là giọng đọc thử nghiệm.'
```

Chỉ đọc tệp cục bộ, bật chế độ Hugging Face offline, từ chối ghi đè; mặc định preset Adam, 16 bước, CFG 3, sway 0. Có thể thử `--steps 8 --sway -1` trên cùng model nhưng chưa khẳng định chạy nhanh hơn. WAV PCM 16-bit 24 kHz và JSON cạnh đó ghi SHA, thời gian, duration và RTF của **máy host**, không phải số đo Android. RTF mẫu ngắn dưới 1 giây không dùng kết luận hiệu năng.

Test không phụ thuộc model: `python3 -m unittest discover -s tool/vieneu_nano -p 'test_*.py' -v`. Test mock engine không chứng minh model chạy được. Bản spike chưa có Android ORT/sea-g2p, quản lý model, giao diện hoặc routing profile. Chưa kiểm thực inference vì chưa có model trong môi trường; việc đó phải được làm trước khi tuyên bố Nano hoạt động. Kiểm chất lượng/RTF Android và hồi quy Turbo gộp vào QA beta chung khi có bản app chạy được.
