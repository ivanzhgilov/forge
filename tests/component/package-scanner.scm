(define-module (tests component package-scanner)
  #:use-module (srfi srfi-64)
  #:use-module (forge package)
  #:use-module (tests support fixtures)
  #:export (run-tests))

(define (run-tests)
  (let ((root (fixture-path "package-scanner")))

    (test-begin "package scanner")

    (test-equal "find recipes recursively"
                (list
                  (string-append root "/nested/child.scm")
                  (string-append root "/top-level.scm"))
                (scan-package-recipes root))

    (test-equal "ignore non-scheme files"
                '()
                (scan-package-recipes
                  (string-append root "/non-scheme")))

    (test-error "reject non-directory path"
                #t
                (scan-package-recipes
                  (string-append root "/non-scheme/notes.txt")))

    (test-error "reject missing directory"
                #t
                (scan-package-recipes
                  (string-append root "/missing")))

    (test-error "reject non-string path"
                #t
                (scan-package-recipes 123))

    (test-end "package scanner")))
