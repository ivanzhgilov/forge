(define-module (tests integration initramfs)
  #:use-module (forge build)
  #:use-module (forge package)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (run-tests)
  (test-begin "initramfs package")

  (let* ((root (mkdtemp "/tmp/forge initramfs-XXXXXX"))
         (catalog (load-package-catalog "packages"))
         (recipe (car (package-catalog-find catalog "initramfs-demo")))
         (busybox (string-append root "/busybox"))
         (first (string-append root "/profile one"))
         (second (string-append root "/profile two"))
         (output (string-append root "/output"))
         (rejected (string-append root "/rejected")))
    (define (build destination)
      (build-package recipe destination #:build-inputs (list busybox first second)))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (for-each (lambda (path)
                    (mkdir path)
                    (mkdir (string-append path "/bin")))
                  (list busybox first second))
        (copy-file "/bin/true" (string-append busybox "/bin/busybox"))
        (for-each (lambda (profile)
                    (symlink "/bin/true" (string-append profile "/bin/shared")))
                  (list first second))
        (symlink "/bin/true" (string-append first "/bin/first"))
        (symlink "/bin/true" (string-append second "/bin/second"))
        (build output)
        (symlink "/bin/false" (string-append second "/bin/first"))
        (test-error "reject different sources for the same profile path"
                    #t (build rejected))
        (test-assert "do not publish a conflicting image" (not (file-exists? rejected)))

        (let ((archive (string-append output "/boot/initramfs.cpio.gz"))
              (raw (string-append root "/image.cpio"))
              (extracted (string-append root "/extracted")))
          (mkdir extracted)
          (unless (zero?
                    (system* "/bin/sh" "-c"
                             "gzip -dc -- \"$1\" > \"$2\" && cd \"$3\" && \
                             cpio --extract --make-directories --no-absolute-filenames \
                             --no-preserve-owner --quiet < \"$2\""
                             "forge-initramfs-unpack" archive raw extracted))
            (error "unable to unpack initramfs test archive"))
          (for-each (lambda (name)
                      (let ((program (string-append extracted "/profile/bin/" name)))
                        (test-equal "archive contains the executable, independent of the store"
                                    'regular (stat:type (lstat program)))
                        (test-equal "run the extracted profile executable" 0 (system* program))))
                    '("first" "second" "shared"))
          (test-equal "keep only BusyBox and the shell in the boot bin directory"
                      '("." ".." "busybox" "sh")
                      (scandir (string-append extracted "/bin")))
          (test-assert "provide a directory for BusyBox applet links"
                       (file-is-directory? (string-append extracted "/usr/bin")))
          (test-equal "write the newc archive header"
                      "070701"
                      (call-with-input-file raw (lambda (port) (get-string-n port 6))))
          (test-equal "preserve executable init and BusyBox entries"
                      (list #o755 #o755)
                      (map (lambda (file)
                             (stat:perms (stat (string-append extracted file))))
                           '("/init" "/bin/busybox")))
          (test-equal "preserve the relative shell symlink"
                      "busybox" (readlink (string-append extracted "/bin/sh")))))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "initramfs package"))
