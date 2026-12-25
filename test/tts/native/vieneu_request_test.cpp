// Compile the REAL in4up wrapper against the pinned audio.cpp C header, using
// a recording backend, not a model. Verifies request conditioning + ownership.
#include "../../../native/tts_vieneu/vieneu_tts.cpp"
#include <cassert>
#include <map>
#include <iostream>

struct audiocpp_request { std::map<std::string, std::string> options; bool audio = false; float first_sample = 0.f; std::string text; std::string language; };
struct audiocpp_result {};
static bool saw_embedding = false;
static bool saw_audio = false;
static bool force_failure = false;
static std::string observed_codes;
static std::string observed_embedding;
static float observed_first_sample = 0.f;
static std::string observed_text;
static std::string observed_language;

extern "C" {
audiocpp_request * audiocpp_request_create() { return new audiocpp_request; }
void audiocpp_request_free(audiocpp_request * r) { delete r; }
audiocpp_status audiocpp_request_set_text(audiocpp_request * r, const char * text, const char * language) { r->text = text; r->language = language; return AUDIOCPP_OK; }
audiocpp_status audiocpp_request_set_speaking_rate(audiocpp_request *, float) { return AUDIOCPP_OK; }
audiocpp_status audiocpp_request_set_pitch_shift(audiocpp_request *, float) { return AUDIOCPP_OK; }
audiocpp_status audiocpp_request_set_option(audiocpp_request * r, const char * k, const char * v) { r->options[k] = v; return AUDIOCPP_OK; }
audiocpp_status audiocpp_request_set_voice_audio(audiocpp_request * r, const float * samples, size_t n, int rate, int channels) {
    assert(n > 0 && rate > 0 && channels == 1);
    r->audio = true;
    r->first_sample = samples[0];
    return AUDIOCPP_OK;
}
audiocpp_status audiocpp_session_run(audiocpp_session *, const audiocpp_request * r, audiocpp_result ** out) {
    assert(r->options.count("reference_codes_file") == 1);
    observed_text = r->text;
    observed_language = r->language;
    observed_codes = r->options.at("reference_codes_file");
    observed_embedding = r->options.count("speaker_embedding_file") ? r->options.at("speaker_embedding_file") : "";
    observed_first_sample = r->first_sample;
    saw_embedding = r->options.count("speaker_embedding_file");
    saw_audio = r->audio;
    if (force_failure) return AUDIOCPP_ERR_INVALID_ARGUMENT;
    assert(saw_embedding || saw_audio);
    *out = new audiocpp_result;
    return AUDIOCPP_OK;
}
audiocpp_status audiocpp_result_audio(const audiocpp_result *, const float ** out, size_t * frames, int * rate, int * channels) {
    static const float samples[] = {1.f, -1.f, .5f, .5f};
    *out = samples; *frames = 2; *rate = 48000; *channels = 2;
    return AUDIOCPP_OK;
}
void audiocpp_result_free(audiocpp_result * r) { delete r; }
void audiocpp_session_free(audiocpp_session *) {}
void audiocpp_model_free(audiocpp_model *) {}
void audiocpp_registry_free(audiocpp_registry *) {}
const char * audiocpp_last_error() { return "speaker encoder requires non-empty audio"; }
}

static void wave(const fs::path & path, uint16_t value = 10) {
    // PCM16 mono 16kHz, 1600 frames. Valid WAV for native decode_wav_mono.
    std::ofstream out(path, std::ios::binary);
    auto u16 = [&](uint16_t n) { out.put(n & 255); out.put(n >> 8); };
    auto u32 = [&](uint32_t n) { u16(n & 65535); u16(n >> 16); };
    out.write("RIFF", 4); u32(36 + 3200); out.write("WAVEfmt ", 8);
    u32(16); u16(1); u16(1); u32(16000); u32(32000); u16(2); u16(16);
    out.write("data", 4); u32(3200);
    for (int i = 0; i < 1600; ++i) u16(value);
}

int main(int argc, char ** argv) {
    assert(argc == 2);
    const fs::path dir(argv[1]);
    fs::create_directories(dir / "samples");
    const auto codes = dir / "ref_codes.txt";
    const auto embedding = dir / "speaker.emb.txt";
    { std::ofstream out(codes); out << "1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16\n"; }
    { std::ofstream out(embedding); for (int i = 0; i < 192; ++i) out << (i ? ",0.1" : "0.1"); }
    VieneuTtsContext ctx;
    ctx.initialized = true;
    ctx.session = reinterpret_cast<audiocpp_session *>(1);
    ctx.ref_codes_file = codes.string();
    ctx.speaker_embedding_file = embedding.string();
    auto run = [&](bool expect_success) {
        float * pcm = nullptr; uint64_t frames = 0; int rate = 0;
        const auto status = vieneu_tts_synthesize(&ctx, "Xin chào, đây là giọng đọc tiếng Việt của VieNeu.", "vi-VN", 1.f, 1.f, &pcm, &frames, &rate);
        assert((status == VIENEU_TTS_OK) == expect_success);
        if (expect_success) {
            assert(frames == 2 && rate == 48000 && pcm[0] == 0.f && pcm[1] == .5f);
            vieneu_tts_free_audio(pcm);
        } else {
            assert(std::string(vieneu_tts_last_error()).find("speaker encoder requires non-empty audio") != std::string::npos);
        }
    };
    run(true);
    assert(saw_embedding && !saw_audio);
    { std::ofstream out(embedding); out << "256\n"; for (int i = 0; i < 256; ++i) out << "0 "; }
    wave(dir / "samples" / "original.wav");
    run(true);
    assert(!saw_embedding && saw_audio);
    // Two distinct cloned voices, switching A -> B -> A through the real
    // wrapper API. The mock records exactly what inference receives; this
    // verifies routing, not the quality of generated speech.
    const auto other = dir / "other";
    fs::create_directories(other / "samples");
    const auto other_codes = other / "ref_codes.txt";
    { std::ofstream out(other_codes); out << "2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17\n"; }
    wave(other / "samples" / "sample.wav", 5000);
    const auto codes_a = codes.string();
    const auto codes_b = other_codes.string();
    vieneu_tts_select_voice(&ctx, codes_a.c_str(), nullptr);
    run(true);
    assert(observed_text == "Xin chào, đây là giọng đọc tiếng Việt của VieNeu.");
    assert(observed_language == "Auto");
    assert(observed_codes == codes_a && observed_embedding.empty());
    const float sample_a = observed_first_sample;
    vieneu_tts_select_voice(&ctx, codes_b.c_str(), nullptr);
    run(true);
    assert(observed_codes == codes_b && observed_embedding.empty());
    assert(observed_first_sample != sample_a);
    vieneu_tts_select_voice(&ctx, codes_a.c_str(), nullptr);
    run(true);
    assert(observed_codes == codes_a && observed_first_sample == sample_a);
    force_failure = true;
    run(false);
    std::cout << "PASS: text and voice A-B-A request routing; codes + valid embedding; legacy placeholder rejected + real WAV supplied; stereo downmix; native diagnostic preserved\n";
}
