(define-module (tests fixtures package-recipes dependency-resolution build compiler)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "compiler"
      (string->version "1.0")
      "./sources/compiler"
      (list
        (make-dependency "core" (version-exactly (string->version "1.0"))
                         'runtime)))))
