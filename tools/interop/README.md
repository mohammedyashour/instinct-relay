Phone/server interop test (JVM, software keys; no phone). Compiles the real PairCrypto.java against small android.* stubs and checks it against the server's verifier and a WebCrypto unwrap.
  javac -d cls $(find stubs -name '*.java') ../../app/src/com/instinct/relay/PairCrypto.java Harness.java ; node ix.mjs   (adjust the paths inside ix.mjs)
Does not cover Android Keystore itself or PairChannel frames.
