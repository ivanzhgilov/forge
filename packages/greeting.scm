(define-module (packages greeting)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "greeting"
      (string->version "1.0")
      "./sources/greeting"
      (list (make-dependency "greeting-data"
                             (version-exactly (string->version "1.0"))
                             'runtime))
      #:build-commands
      '(("sh" "-ec" "install -Dm755 greeting.sh \"$FORGE_OUT/bin/greeting\"")))
    (make-package
      "greeting-data"
      (string->version "1.0")
      "./sources/greeting-data"
      '()
      #:build-commands
      '(("sh" "-ec" "install -Dm644 message.txt \"$FORGE_OUT/share/greeting/message.txt\"")))))
