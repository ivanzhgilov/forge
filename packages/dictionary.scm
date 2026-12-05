(define-module (packages dictionary)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "dictionary"
      (string->version "1.0")
      "./sources/dictionary"
      '()
      #:build-commands
      '(("make" "-sB")
        ("sh" "-ec" "install -Dm755 build/dictionary \"$FORGE_OUT/bin/dictionary\"")))))
