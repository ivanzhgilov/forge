(define-module (tests component build-store)
  #:use-module (forge store)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (write-file path contents)
  (call-with-output-file path
                         (lambda (port) (display contents port))))

(define (run-tests)
  (test-begin "build store")

  (let* ((root (mkdtemp "/tmp/forge-store-test-XXXXXX"))
         (store (string-append root "/store"))
         (output (string-append root "/output"))
         (artifact (string-append output "/artifact"))
         (first (make-string 64 #\a))
         (second (make-string 64 #\b))
         (third (make-string 64 #\c)))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (mkdir output)
        (write-file artifact "original")
        (chmod artifact #o755)
        (test-eq "report a cache miss before the store exists"
                 #f (store-lookup store first))
        (let* ((object (store-publish store first output))
               (stored-file (string-append object "/artifact")))
          (test-equal "address the object by its tree hash"
                      (string-append (canonicalize-path store) "/objects/"
                                     (tree-hash output))
                      object)
          (test-equal "look up the published object by build key"
                      object (store-lookup store first))
          (test-equal "publishing the same output again is idempotent"
                      object (store-publish store first output))
          (test-equal "reuse identical content across keys"
                      object (store-publish store second output))
          (test-eq "report a miss for a key without an index"
                   #f (store-lookup store third))

          (write-file artifact "different")
          (test-error "preserve an existing key on a conflicting publish"
                      #t (store-publish store first output))
          (test-equal "the original index still resolves"
                      object (store-lookup store first))

          (chmod stored-file #o644)
          (test-error "detect a changed executable bit"
                      #t (store-lookup store first))
          (chmod stored-file #o755)
          (write-file stored-file "corrupted")
          (test-error "detect corrupted output"
                      #t (store-lookup store second))

          (delete-file stored-file)
          (rmdir object)
          (test-error "report a missing indexed object"
                      #t (store-lookup store first)))

        (write-file (string-append store "/keys/" third) "../invalid\n")
        (test-error "reject a malformed index"
                    #t (store-lookup store third))
        (test-error "reject a malformed build key"
                    #t (store-lookup store "../invalid")))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "build store"))
