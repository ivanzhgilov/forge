(define-module (tests component profile)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge profile)
  #:use-module (forge version)
  #:use-module (ice-9 ftw)
  #:use-module (ice-9 textual-ports)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (make-test-package name version dependencies)
  (make-package name (string->version version) "source" dependencies))

(define (runtime-input name)
  (make-dependency name (any-version) 'runtime))

(define (write-file path contents)
  (call-with-output-file path
                         (lambda (port) (display contents port))))

(define (run-tests)
  (test-begin "create package profiles")

  (let* ((root (mkdtemp "/tmp/forge-profile-test-XXXXXX"))
         (app (make-test-package "app" "1.0"
                                 (list (runtime-input "runtime")
                                       (make-dependency "tool" (any-version) 'build))))
         (runtime (make-test-package "runtime" "1.0"
                                     (list (runtime-input "data"))))
         (data (make-test-package "data" "1.0" '()))
         (tool (make-test-package "tool" "1.0" '()))
         (catalog (make-package-catalog (list runtime data tool)))
         (plan (resolve-dependencies catalog app))
         (app-output (string-append root "/app"))
         (runtime-output (string-append root "/runtime"))
         (data-output (string-append root "/data"))
         (outputs (list (cons app app-output) (cons runtime runtime-output)
                        (cons data data-output)))
         (profile (string-append root "/profile"))
         (conflict (string-append root "/conflict")))
    (dynamic-wind
      (lambda () #t)
      (lambda ()
        (for-each mkdir (list app-output runtime-output data-output
                              (string-append app-output "/bin")
                              (string-append runtime-output "/bin")))
        (write-file (string-append app-output "/bin/app") "app")
        (write-file (string-append runtime-output "/bin/runtime") "runtime")
        (write-file (string-append data-output "/data") "data")
        (symlink "app" (string-append app-output "/bin/alias"))

        (let* ((pkg (make-package "demo" (string->version "1.0") "source"
                                  (list (runtime-input "data"))
                                  #:layout '(("resources/msg" (dependency "data" "data"))
                                             ("extra" (output "info")))))
               (dir (string-append root "/demo"))
               (bin (string-append dir "/bin"))
               (command (string-append bin "/demo"))
               (target (string-append root "/layout with spaces"))
               (resolved (resolve-dependencies (make-package-catalog (list data)) pkg))
               (results (acons pkg dir outputs)))
          (mkdir dir)
          (mkdir bin)
          (write-file (string-append dir "/info") "own")
          (write-file command
                      "#!/bin/sh\nset -eu\ntest \"$1\" = 'one arg' && test \"$(cat \"${0%/*}/resources/msg\")\" = data && test \"$(cat \"${0%/*}/extra\")\" = own\n")
          (chmod command #o755)
          (create-profile resolved (list pkg) results target)
          (test-equal "run through a relocatable launcher with arguments" 0
                      (system* (string-append target "/bin/demo") "one arg"))
          (test-equal "link the resolved dependency file"
                      (canonicalize-path (string-append data-output "/data"))
                      (readlink (string-append target "/libexec/demo/resources/msg")))
          (delete-file (string-append dir "/info"))
          (test-error "reject missing layout resources" #t
                      (create-profile resolved (list pkg) results conflict))
          (test-assert "do not publish an incomplete layout" (not (file-exists? conflict))))

        (test-equal "publish the profile with a build-only output missing"
                    (string-append (canonicalize-path root) "/profile")
                    (create-profile plan (list app) outputs profile))
        (test-equal "merge shared directories and link both package outputs"
                    (list (string-append (canonicalize-path app-output) "/bin/app")
                          (string-append (canonicalize-path runtime-output) "/bin/runtime"))
                    (list (readlink (string-append profile "/bin/app"))
                          (readlink (string-append profile "/bin/runtime"))))
        (test-equal "link files from transitive runtime dependencies"
                    "data"
                    (call-with-input-file (string-append profile "/data")
                                          get-string-all))
        (test-equal "preserve resolution of relative symlinks in package output"
                    "app"
                    (call-with-input-file (string-append profile "/bin/alias")
                                          get-string-all))
        (test-error "reject an existing profile destination"
                    #t (create-profile plan (list app) outputs profile))
        (test-error "reject an absent runtime output"
                    #t (create-profile plan (list app) (list (cons app app-output))
                                       conflict))

        (write-file (string-append runtime-output "/bin/app") "conflict")
        (test-assert "report the path and both packages on a collision"
                     (catch 'misc-error
                            (lambda ()
                              (create-profile plan (list app) outputs conflict)
                              #f)
                            (lambda (key subr message args data)
                              (and (member "bin/app" args)
                                   (member "app@1.0" args)
                                   (member "runtime@1.0" args)))))
        (test-assert "leave no partial profile after a collision"
                     (not (file-exists? conflict)))
        (test-equal "clean the profile staging directory on success and failure"
                    '("." ".." "app" "data" "demo" "layout with spaces" "profile" "runtime")
                    (sort (scandir root) string<?)))
      (lambda ()
        (system* "rm" "-rf" "--" root))))

  (test-end "create package profiles"))
