(define-module (forge store hash)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (ice-9 binary-ports)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 popen)
  #:use-module (rnrs bytevectors)
  #:use-module (srfi srfi-1)
  #:use-module (srfi srfi-13)
  #:export (build-key tree-hash sha256-digest? profile-input-hash))

(define (sha256-digest? value)
  (and (string? value)
       (= (string-length value) 64)
       (string-every (lambda (character)
                       (or (char<=? #\0 character #\9)
                           (char<=? #\a character #\f)))
                     value)))

(define (file-hash path)
  (let ((pipe (open-pipe* OPEN_READ "sha256sum" "--zero" "--" path))
        (digest #f)
        (status #f))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (let ((bytes (get-bytevector-n pipe 64)))
          (unless (eof-object? bytes)
            (set! digest (utf8->string bytes))))
        (get-bytevector-all pipe))
      (lambda ()
        (set! status (close-pipe pipe))))
    (unless (and (zero? status) (sha256-digest? digest))
      (error "unable to compute SHA-256" path status))
    digest))

(define (datum-hash datum)
  (let* ((directory (mkdtemp "/tmp/forge-hash-XXXXXX"))
         (path (string-append directory "/manifest")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (call-with-output-file path
                               (lambda (port)
                                 (set-port-encoding! port "UTF-8")
                                 (write datum port)))
        (file-hash path))
      (lambda ()
        (when (file-exists? path)
          (delete-file path))
        (rmdir directory)))))

(define (tree-entry root relative)
  (let* ((path (string-append root "/" relative))
         (metadata (lstat path))
         (type (stat:type metadata))
         (mode (stat:perms metadata)))
    (list relative type mode
          (case type
            ((directory)
             (let ((names (scandir path
                                   (lambda (name)
                                     (not (member name '("." ".."))))
                                   string<?)))
               (unless names
                 (error "unable to list directory for hashing" path))
               (map (lambda (name)
                      (tree-entry root
                                  (if (string=? relative ".")
                                    name
                                    (string-append relative "/" name))))
                    names)))
            ((regular) (file-hash path))
            ((symlink) (readlink path))
            (else (error "unsupported entry in hashed tree" path type))))))

(define (tree-hash directory)
  (unless (eq? 'directory (stat:type (stat directory)))
    (error "expected a directory to hash" directory))
  (datum-hash (list 'forge-tree-v1
                    (tree-entry (canonicalize-path directory) "."))))

(define (profile-input-hash entries)
  (datum-hash (list 'forge-profile-input-v1 entries)))

(define (source-hash package path)
  (let ((name (package-source-file-name package)))
    (if name
      (let ((info (stat path)))
        (unless (eq? 'regular (stat:type info))
          (error "package source must be a regular file" path))
        (datum-hash (list 'forge-file-v1 name (stat:perms info) (file-hash path))))
      (tree-hash path))))

(define* (build-key package #:key (source-root (getcwd))
                    (build-inputs '()) (runtime-inputs '()))
  (unless (package? package)
    (error "expected a package" package))
  (unless (and (list? build-inputs) (every sha256-digest? build-inputs)
               (list? runtime-inputs) (every sha256-digest? runtime-inputs))
    (error "expected ordered lists of SHA-256 input digests"
           build-inputs runtime-inputs))

  (let* ((source (package-source package))
         (path (if (string-prefix? "/" source)
                 source
                 (string-append source-root "/" source))))
    (datum-hash (list 'forge-build-v1
                      (package-name package)
                      (version->string (package-version package))
                      (source-hash package path)
                      (if (null? (package-install package))
                        (package-build-commands package)
                        (list 'install-v1 (package-build-commands package)
                              (package-install package)))
                      (list 'build build-inputs)
                      (list 'runtime runtime-inputs)))))
