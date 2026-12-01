(define-module (forge store objects)
  #:use-module (forge store hash)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-13)
  #:export (store-lookup store-publish))

(define (path-metadata path)
  (catch 'system-error
         (lambda () (lstat path))
         (lambda args
           (if (= (system-error-errno args) ENOENT)
             #f
             (apply throw args)))))

(define (require-build-key key)
  (unless (sha256-digest? key)
    (error "expected a SHA-256 build key" key)))

(define (read-index path)
  (let ((metadata (path-metadata path)))
    (and metadata
         (begin
           (unless (eq? (stat:type metadata) 'regular)
             (error "invalid store index entry" path))
           (call-with-input-file path
                                 (lambda (port)
                                   (let ((digest (get-string-n port 64)))
                                     (unless (and (sha256-digest? digest)
                                                  (eqv? (read-char port) #\newline)
                                                  (eof-object? (read-char port)))
                                       (error "invalid store index entry" path))
                                     digest)))))))

(define (verified-object path digest)
  (let ((metadata (path-metadata path)))
    (unless (and metadata (eq? (stat:type metadata) 'directory))
      (error "store object is missing or is not a directory" path))
    (unless (string=? digest (tree-hash path))
      (error "store object failed its integrity check" path))
    path))

(define (store-lookup root key)
  (require-build-key key)
  (let ((digest (read-index (string-append root "/keys/" key))))
    (and digest
         (verified-object (string-append (canonicalize-path root) "/objects/" digest)
                          digest))))

(define (ensure-directory path)
  (catch 'system-error
         (lambda () (mkdir path))
         (lambda args
           (unless (= (system-error-errno args) EEXIST)
             (apply throw args))))
  (unless (eq? (stat:type (lstat path)) 'directory)
    (error "expected a store directory" path)))

(define (run-command message . command)
  (let ((status (apply system* command)))
    (unless (zero? status)
      (error message command status))))

(define (publish-index index digest)
  (let* ((temporary (mkdtemp (string-append (dirname index) "/.index-XXXXXX")))
         (staged-index (string-append temporary "/key")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (call-with-output-file staged-index
                               (lambda (port)
                                 (display digest port)
                                 (newline port)))
        (catch 'system-error
               (lambda () (link staged-index index))
               (lambda args
                 (unless (= (system-error-errno args) EEXIST)
                   (apply throw args))
                 (unless (equal? digest (read-index index))
                   (error "build key already points to a different store object" index)))))
      (lambda ()
        (when (file-exists? staged-index)
          (delete-file staged-index))
        (rmdir temporary)))))

(define (store-publish root key directory)
  (require-build-key key)
  (let* ((source (canonicalize-path directory))
         (root (string-append (canonicalize-path (dirname root)) "/" (basename root)))
         (objects (string-append root "/objects"))
         (keys (string-append root "/keys")))
    (unless (eq? (stat:type (stat source)) 'directory)
      (error "expected a build output directory" source))
    (when (or (string=? source root)
              (string-prefix? (string-append source "/") root)
              (string=? source "/"))
      (error "store must be outside the build output directory" root))

    (ensure-directory root)
    (ensure-directory objects)
    (ensure-directory keys)
    (let* ((temporary (mkdtemp (string-append objects "/.publish-XXXXXX")))
           (staged-object (string-append temporary "/object")))
      (dynamic-wind
        (lambda () #t)
        (lambda ()
          (run-command "unable to copy build output" "cp" "-a" "--"
                       source staged-object)
          (let* ((digest (tree-hash staged-object))
                 (object (string-append objects "/" digest))
                 (index (string-append keys "/" key)))
            (unless (path-metadata object)
              (run-command "unable to publish store object" "mv" "-nT" "--"
                           staged-object object))
            (verified-object object digest)
            (publish-index index digest)
            object))
        (lambda ()
          (run-command "unable to clean store staging directory" "rm" "-rf" "--"
                       temporary))))))
