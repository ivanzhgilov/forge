(define-module (packages forge)
  #:use-module (ice-9 rdelim)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "forge"
      (string->version
        (call-with-input-file
          (string-append (dirname (current-filename)) "/../src/forge/VERSION")
          read-line))
      "./src"
      '()
      #:build-commands '(("sh" "-ec" "make -s build BUILD_DIR=build >&2 && cp -R build/. \"$FORGE_OUT/\"")))))
