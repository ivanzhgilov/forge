(define-module (packages consumers)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (map (lambda (name)
         (make-package name (string->version "1.0") "source"
                       (list (make-dependency "hello"
                                              (version-exactly (string->version "1.10")) 'build))
                       #:build-commands
                       `(("sh" "-ec" "printf '%s' \"$1\" > \"$FORGE_OUT/name\"" "build" ,name))))
       '("left" "right")))
