(define-module (tests component initramfs)
  #:use-module (forge initramfs)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-13)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (run-tests)
  (test-begin "stage a minimal initramfs")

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
                    (sort (scandir root) string<?)))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "stage a minimal initramfs"))
