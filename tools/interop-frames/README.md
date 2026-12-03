Frame-format cross-check: the real PairChannel.java (with a stub PairCrypto holding a fixed key) against the Instinct-side Python reference client (instinct_mailbox.py, needs `cryptography`).
  javac -d cls $(find stubs -name '*.java') src/com/instinct/relay/*.java ../../app/src/com/instinct/relay/PairChannel.java ; python3 run.py   (paths inside run.py are /tmp/fx, adjust)
Covers: both directions, AAD section and direction binding, tamper, replay, counter gaps, section opt-out. Does not cover Keystore.
