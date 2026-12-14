// Run the production Great Library vocabulary sink and Hive regression suite
// in the vocabulary integration lane as well as the Great Library lane. The
// latter can be skipped by earlier unrelated project gates, so neither lane's
// success should be inferred from the other's result.
import '../great_library/pack_vocab_multilingual_test.dart' as library_import;

void main() => library_import.main();
