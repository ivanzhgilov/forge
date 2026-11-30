(define-module (tests fixtures package-recipes dependency-resolution app)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:export (packages))

(define packages
  (list
    (make-package
      "app"
      (string->version "1.0")
      "./sources/app"
      (list
        (make-dependency "library" (any-version) 'runtime)
        (make-dependency "compiler" (any-version) 'build)))))
