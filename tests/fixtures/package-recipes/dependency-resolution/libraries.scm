(define-module (tests fixtures package-recipes dependency-resolution libraries)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "library"
      (string->version "2.0")
      "./sources/library-2"
      (list
        (make-dependency "core" (version-exactly (string->version "2.0"))
                         'runtime)))

    (make-package
      "library"
      (string->version "1.0")
      "./sources/library-1"
      (list
        (make-dependency "core" (version-exactly (string->version "1.0"))
                         'runtime)))

    (make-package "core" (string->version "1.0") "./sources/core-1" '())
    (make-package "core" (string->version "2.0") "./sources/core-2" '())))
