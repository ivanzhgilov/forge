(define-module (tests component initramfs)
  #:use-module (forge initramfs)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-13)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (run-tests)
  (test-begin "minimal initramfs")

  (let* ((root (mkdtemp "/tmp/forge-initramfs-test-XXXXXX"))
         (source (string-append root "/fixture.c"))
         (static (string-append root "/static"))
         (dynamic (string-append root "/dynamic"))
         (tree (string-append root "/image tree"))
         (rejected (string-append root "/rejected")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (call-with-output-file source
                               (lambda (port) (display "int main(void) { return 0; }\n" port)))
        (unless (and (zero? (system* "cc" "-static" "-o" static source))
                     (zero? (system* "cc" "-o" dynamic source)))
          (error "unable to compile initramfs test fixtures"))

        (test-equal "publish the staged tree"
                    (string-append (canonicalize-path root) "/image tree")
                    (stage-initramfs static tree))
        (test-equal "create a relative shell symlink"
                    "busybox" (readlink (string-append tree "/bin/sh")))
        (test-equal "copy an executable binary"
                    0 (status:exit-val (system* (string-append tree "/bin/busybox"))))
        (let ((init (string-append tree "/init")))
          (test-equal "make init executable"
                      #o755 (stat:perms (stat init)))
          (let ((script (call-with-input-file init get-string-all)))
            (test-assert "use the staged shell and emit the readiness marker"
                         (and (string-prefix? "#!/bin/sh\n" script)
                              (string-contains script "Forge initramfs ready")))))

        (test-error "reject dynamic executables"
                    #t (stage-initramfs dynamic rejected))
        (test-assert "leave no destination after rejection"
                     (not (file-exists? rejected)))
        (test-error "preserve an existing initramfs tree"
                    #t (stage-initramfs static tree))
        (test-assert "keep the existing init file"
                     (file-exists? (string-append tree "/init")))
        (test-equal "clean staging directories on success and failure"
                    '("." ".." "dynamic" "fixture.c" "image tree" "static")
                    (sort (scandir root) string<?))

        (let ((archive (string-append root "/initramfs image.cpio.gz"))
              (raw (string-append root "/image.cpio"))
              (extracted (string-append root "/extracted")))
          (test-error "reject archives placed inside the tree"
                      #t (pack-initramfs tree (string-append tree "/archive.gz")))
          (test-equal "publish a compressed archive"
                      (string-append (canonicalize-path root) "/initramfs image.cpio.gz")
                      (pack-initramfs tree archive))
          (test-error "protect an existing archive"
                      #t (pack-initramfs tree archive))
          (mkdir extracted)
          (unless (zero?
                    (system* "/bin/sh" "-c"
                             "gzip -dc -- \"$1\" > \"$2\" && cd \"$3\" && \
                             cpio --extract --make-directories --no-absolute-filenames \
                             --no-preserve-owner --quiet < \"$2\""
                             "forge-initramfs-unpack" archive raw extracted))
            (error "unable to unpack initramfs test archive"))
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

  (test-end "minimal initramfs"))
