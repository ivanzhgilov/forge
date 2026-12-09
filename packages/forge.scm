(define-module (packages forge)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "forge"
      (string->version "0.1.0")
      "./src"
      '()
      #:build-commands '(("sh" "-ec" "make -s build BUILD_DIR=build >&2 && cp -R build/. \"$FORGE_OUT/\"")))))
