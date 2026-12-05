(define-module (forge initramfs)
  #:use-module (ice-9 popen)
  #:use-module (ice-9 regex)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-13)
  #:export (stage-initramfs pack-initramfs))

(define (require-static-elf path)
  (let* ((pipe (open-pipe* OPEN_READ "readelf" "-W" "-l" "-d" "--" path))
         (headers (get-string-all pipe))
         (status (close-pipe pipe)))
    (unless (and (zero? status)
                 (string-match "(^|\n)[ \t]*LOAD[ \t]" headers)
                 (not (string-match "(^|\n)[ \t]*INTERP[ \t]" headers))
                 (not (string-contains headers "(NEEDED)")))
      (error "expected a statically linked BusyBox executable" path))))

(define (stage-initramfs busybox destination)
  (unless (and (string? busybox) (not (string-null? busybox)))
    (error "expected a BusyBox path" busybox))
  (unless (and (string? destination) (not (string-null? destination)))
    (error "expected an initramfs destination path" destination))

  (let* ((source (canonicalize-path busybox))
         (parent (canonicalize-path (dirname destination)))
         (prefix (if (string=? parent "/") "/" (string-append parent "/")))
         (destination (string-append prefix (basename destination))))
    (unless (eq? 'regular (stat:type (stat source)))
      (error "expected a BusyBox file" source))
    (let* ((temporary (mkdtemp (string-append prefix ".forge-initramfs-XXXXXX")))
           (tree (string-append temporary "/tree"))
           (binary (string-append tree "/bin/busybox"))
           (init (string-append tree "/init")))
      (dynamic-wind
        (lambda () #t)
        (lambda ()
          (mkdir tree)
          (mkdir (string-append tree "/bin"))
          (copy-file source binary)
          (require-static-elf binary)
          (chmod binary #o755)
          (symlink "busybox" (string-append tree "/bin/sh"))
          (call-with-output-file init
                                 (lambda (port)
                                   (display "#!/bin/sh
                                            export PATH=/bin
                                            /bin/busybox --install -s /bin || exit 1
                                            printf '%s\\n' 'Forge initramfs ready'
                                            exec /bin/sh -i
                                            "
                                            port)))
          (chmod init #o755)
          (unless (and (zero? (system* "mv" "-nT" "--" tree destination))
                       (not (file-exists? tree)))
            (error "unable to publish initramfs tree" destination))
          destination)
        (lambda ()
          (unless (zero? (system* "rm" "-rf" "--" temporary))
            (error "unable to clean initramfs staging directory" temporary)))))))

(define (pack-initramfs tree destination)
  (unless (and (string? tree) (not (string-null? tree)))
    (error "expected an initramfs tree path" tree))
  (unless (and (string? destination) (not (string-null? destination)))
    (error "expected an initramfs archive path" destination))

  (let* ((tree (canonicalize-path tree))
         (parent (canonicalize-path (dirname destination)))
         (prefix (if (string=? parent "/") "/" (string-append parent "/")))
         (destination (string-append prefix (basename destination))))
    (unless (eq? 'directory (stat:type (stat tree)))
      (error "expected an initramfs directory" tree))
    (when (or (string=? tree "/")
              (string-prefix? (string-append tree "/") prefix))
      (error "initramfs archive must be outside the source tree" destination))

    (let* ((temporary (mkdtemp (string-append prefix ".forge-initramfs-XXXXXX")))
           (archive (string-append temporary "/archive.gz")))
      (dynamic-wind
        (lambda () #t)
        (lambda ()
          (unless (zero?
                    (system* "/bin/sh" "-c"
                             "cd \"$1\" && \
                             find . -print0 > \"$2/entries\" && \
                             cpio --null --create --format=newc --owner=0:0 --quiet \
                             < \"$2/entries\" > \"$2/archive.cpio\" && \
                             gzip -n -c -- \"$2/archive.cpio\" > \"$2/archive.gz\""
                             "forge-initramfs-pack" tree temporary))
            (error "unable to create compressed initramfs archive" tree))
          (unless (and (zero? (system* "mv" "-nT" "--" archive destination))
                       (not (file-exists? archive)))
            (error "unable to publish initramfs archive" destination))
          destination)
        (lambda ()
          (unless (zero? (system* "rm" "-rf" "--" temporary))
            (error "unable to clean initramfs staging directory" temporary)))))))
