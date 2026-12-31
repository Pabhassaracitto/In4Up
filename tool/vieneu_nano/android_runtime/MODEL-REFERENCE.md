# Ghim model Nano thử nghiệm

Nguồn: https://huggingface.co/pnnbao-ump/VieNeu-TTS-v3-Nano, revision `58743fbdfbc6675cfdbe7b6f6d75489660cb16d9`. Tại revision này model card và `LICENSE`/`NOTICE` tuyên bố Apache-2.0. Cần kiểm đầy đủ quyền dữ liệu huấn luyện và các điều kiện phân phối trước stable. Metadata dưới đây là **LFS SHA-256 do nguồn chính chủ công bố**, chưa đối chiếu với tệp đã tải trong sandbox.

| Tệp | Bytes | SHA-256 |
|---|---:|---|
| `text_encoder.onnx` | 26519943 | `204f02cccae1f16ccb2d3840f05721a37fe250b82cbd456337a0ccb49615e4bf` |
| `duration_predictor.onnx` | 727809 | `20fd7fa60006d0a48ee82e0451b3f920d2052588c083c756cce669f3947c0a68` |
| `vector_estimator.onnx` | 155132418 | `c6c1d4398ca35d3ad1bd3f0459413d1b975d09e7f2f3a2b4493a7b92bbf6ce93` |
| `codec_decoder.onnx` | 99319941 | `b0ab15e7828a39d53679e25b1ba4ba415a61311307202a6323130b9e1cc3029d` |
| `constants.npz` | 53448 | `7c011938effe41687a9af85107a31a040dfcf0fb3d0f048ec10f4fb65c1a8829` |

`config.json`: 2927 bytes, Git blob ID `28775f73b90821ca586215eedc7c20be83d02ee3` (không phải SHA-256). Tổng 4 graph + constants + config 281756486 bytes. Catalog giọng lấy từ SDK riêng, phải ghim/xác minh riêng. Không tải model tự động, không đưa graph/giọng vào Git hoặc APK.
