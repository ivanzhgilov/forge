(define-module (tests unit package)
  #:use-module (srfi srfi-64)
  #:use-module (forge package)
  #:use-module (forge dependency)
  #:use-module (forge version)
  #:export (run-tests))

(define (run-tests)
  (let* ((version (string->version "1.0.0"))
         (dependency
           (make-dependency
             "hello"
             (version-at-least (string->version "1.0"))
             'runtime))
         (package
           (make-package
             "greeting"
             version
             "./sources/greeting"
             (list dependency))))

    (test-begin "package")

    (test-assert "package type"
                 (package? package))

    (test-equal "package name"
                "greeting"
                (package-name package))
    (test-error "reject non-string package name"
                #t
                (make-package
                  123
                  version
                  "./sources/invalid"
                  '()))

    (test-error "reject empty package name"
                #t
                (make-package
                  ""
                  version
                  "./sources/invalid"
                  '()))

    (test-assert "package version is a version object"
                 (version? (package-version package)))

    (test-equal "package version"
                "1.0.0"
                (version->string (package-version package)))

    (test-error "reject non-string package source"
                #t
                (make-package
                  "invalid"
                  version
                  123
                  '()))

    (test-error "reject empty package source"
                #t
                (make-package
                  "invalid"
                  version
                  ""
                  '()))

    (test-eq "package dependency"
             dependency
             (car (package-dependencies package)))

    (test-equal "package without dependencies"
                '()
                (package-dependencies
                  (make-package
                    "empty"
                    (string->version "1.0")
                    "./sources/empty"
                    '())))

    (test-error "reject string version"
                #t
                (make-package
                  "invalid"
                  "1.0"
                  "./sources/invalid"
                  '()))

    (test-error "reject non-dependency elements"
                #t
                (make-package
                  "invalid"
                  (string->version "1.0")
                  "./sources/invalid"
                  (list "hello")))

    (test-error "reject non-list dependencies"
                #t
                (make-package
                  "invalid"
                  (string->version "1.0")
                  "./sources/invalid"
                  'invalid))

    (test-error "reject improper dependency lists"
                #t
                (make-package
                  "invalid"
                  (string->version "1.0")
                  "./sources/invalid"
                  (cons dependency 'invalid)))

    (test-equal "existing packages have no build commands"
                '()
                (package-build-commands package))

    (let ((commands '(("make") ("make" "install" "DESTDIR=some path" ""))))
      (test-equal "keep build command order and argument boundaries"
                  commands
                  (package-build-commands
                    (make-package "greeting" version "./sources/greeting"
                                  (list dependency)
                                  #:build-commands commands))))

    (for-each
      (lambda (example)
        (test-error (car example)
                    #t
                    (make-package "greeting" version "./sources/greeting" '()
                                  #:build-commands (cadr example))))
      '(("reject a string in place of build commands" "make")
        ("reject an improper list of build commands" (("make") . invalid))
        ("reject a command expressed as a string" ("make"))
        ("reject an empty build command" (()))
        ("reject an empty program name" (("" "install")))
        ("reject an improper argument list" (("make" . "install")))
        ("reject a non-string argument" (("make" 1)))))

    (test-end "package")))
