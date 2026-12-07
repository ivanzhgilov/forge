(define-module (tests component build-key)
  #:use-module (forge package)
  #:use-module (forge store)
  #:use-module (forge version)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (package-with name version source commands)
  (make-package name (string->version version) source '()
                #:build-commands commands))

(define (write-file path contents)
  (call-with-output-file path
                         (lambda (port) (display contents port))))

(define (run-tests)
  (test-begin "build keys")

  (let* ((root (mkdtemp "/tmp/forge-build-key-test-XXXXXX"))
         (source (string-append root "/source"))
         (copy (string-append root "/copy"))
         (file (string-append source "/script"))
         (link (string-append source "/link"))
         (commands '(("sh" "a b" "c")))
         (package (package-with "example" "1.0" "source" commands))
         (first (make-string 64 #\a))
         (second (make-string 64 #\b)))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir source #o755)
        (mkdir copy #o755)
        (write-file file "initial")
        (chmod file #o644)
        (symlink "script" link)
        (symlink "script" (string-append copy "/link"))
        (write-file (string-append copy "/script") "initial")
        (chmod (string-append copy "/script") #o644)

        (let ((key (build-key package #:source-root root))
              (tree (tree-hash source)))
          (test-assert "installation changes the build key"
                       (not (string=? key
                                      (build-key (make-package "example" (string->version "1.0")
                                                               "source" '() #:build-commands commands
                                                               #:install '((file "script")))
                                                 #:source-root root))))
          (test-equal "return a SHA-256 digest" 64 (string-length key))
          (test-equal "ignore source root paths and directory insertion order"
                      key
                      (build-key (package-with "example" "1.0" "copy" commands)
                                 #:source-root root))
          (utime file 0 0)
          (test-equal "ignore file timestamps" tree (tree-hash source))

          (chmod file #o755)
          (test-assert "include file permissions"
                       (not (string=? tree (tree-hash source))))
          (chmod file #o644)

          (delete-file link)
          (symlink "./script" link)
          (test-assert "include the literal symlink target"
                       (not (string=? tree (tree-hash source))))
          (delete-file link)
          (symlink "script" link)

          (test-assert "preserve command argument boundaries"
                       (not (string=? key
                                      (build-key (package-with "example" "1.0" "source"
                                                               '(("sh" "a" "b c")))
                                                 #:source-root root))))
          (test-assert "include package versions"
                       (not (string=? key
                                      (build-key (package-with "example" "2.0" "source"
                                                               commands)
                                                 #:source-root root))))

          (let ((with-inputs (build-key package #:source-root root
                                        #:build-inputs (list first second))))
            (test-assert "include input digests"
                         (not (string=? key with-inputs)))
            (test-assert "preserve dependency order"
                         (not (string=? with-inputs
                                        (build-key package #:source-root root
                                                   #:build-inputs (list second first)))))
            (test-assert "distinguish build from runtime inputs"
                         (not (string=? with-inputs
                                        (build-key package #:source-root root
                                                   #:runtime-inputs (list first second))))))

          (write-file file "changed")
          (test-assert "include source contents in the build key"
                       (not (string=? key (build-key package #:source-root root))))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "build keys"))
