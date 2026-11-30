(define-module (tests unit resolver)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (srfi srfi-64)
  #:export (run-tests))

(define (test-package name version . dependencies)
  (make-package name
                (string->version version)
                (string-append "./sources/" name)
                dependencies))

(define (runtime-dependency name)
  (make-dependency name (any-version) 'runtime))

(define (resolve root . packages)
  (resolve-dependencies (make-package-catalog packages) root))

(define (edge-description edge)
  (list (package-name (dependency-edge-source edge))
        (package-name (dependency-edge-target edge))
        (dependency-edge-kind edge)))

(define (resolution-failure root . packages)
  (catch 'dependency-resolution-error
         (lambda () (apply resolve root packages))
         (lambda (key reason path . details)
           (list reason path))))

(define (run-tests)
  (test-begin "dependency resolver")

  (let* ((root (test-package "app" "1.0"))
         (plan (resolve root)))
    (test-assert "return a build plan" (build-plan? plan))
    (test-equal "include the root without dependencies"
                (list root)
                (build-plan-packages plan))
    (test-equal "standalone root has no edges"
                '()
                (build-plan-edges plan)))

  (let* ((old-library (test-package "lib" "1.9"))
         (new-library (test-package "lib" "1.10"))
         (tool (test-package "tool" "1.0" (runtime-dependency "lib")))
         (root (test-package "app" "1.0"
                             (make-dependency "tool" (any-version) 'build)
                             (runtime-dependency "lib")))
         (plan (resolve root old-library tool new-library)))
    (test-equal "select the newest version and build shared dependencies once"
                (list new-library tool root)
                (build-plan-packages plan))
    (test-assert "return typed dependency edges"
                 (dependency-edge? (car (build-plan-edges plan))))
    (test-equal "keep edge directions and dependency kinds"
                '(("tool" "lib" runtime)
                  ("app" "tool" build)
                  ("app" "lib" runtime))
                (map edge-description (build-plan-edges plan)))
    (test-equal "catalog insertion order does not affect the build order"
                (build-plan-packages plan)
                (build-plan-packages
                  (resolve root new-library tool old-library))))

  (let* ((lib-1 (test-package "lib" "1.0"))
         (lib-2 (test-package "lib" "2.0"))
         (consumer (test-package
                     "consumer" "1.0"
                     (make-dependency "lib"
                                      (version-exactly (string->version "1.0"))
                                      'runtime)))
         (root (test-package "app" "1.0"
                             (runtime-dependency "lib")
                             (runtime-dependency "consumer"))))
    (test-equal "retry a version when a later branch conflicts"
                (list lib-1 consumer root)
                (build-plan-packages (resolve root lib-1 lib-2 consumer)))
    (test-equal "report a conflict with an already selected version"
                '(version-conflict ("app" "consumer" "lib"))
                (resolution-failure root lib-2 consumer)))

  (let* ((old-library (test-package "lib" "1.0"))
         (new-library (test-package "lib" "2.0"
                                    (runtime-dependency "app")))
         (root (test-package "app" "1.0" (runtime-dependency "lib"))))
    (test-equal "retry a version when another candidate introduces a cycle"
                (list old-library root)
                (build-plan-packages (resolve root new-library old-library)))
    (test-equal "report the full cycle"
                '(dependency-cycle ("app" "lib" "app"))
                (resolution-failure root new-library)))

  (let* ((root (test-package "app" "1.0" (runtime-dependency "lib")))
         (library (test-package "lib" "1.0" (runtime-dependency "missing"))))
    (test-equal "report the path to a missing transitive package"
                '(missing-package ("app" "lib" "missing"))
                (resolution-failure root library)))

  (let ((root (test-package
                "app" "1.0"
                (make-dependency "lib"
                                 (version-at-least (string->version "2.0"))
                                 'runtime))))
    (test-equal "report when the catalog has no matching version"
                '(version-conflict ("app" "lib"))
                (resolution-failure root (test-package "lib" "1.0")))
    (test-error "reject an invalid catalog"
                #t
                (resolve-dependencies 'invalid root)))

  (test-error "reject an invalid root"
              #t
              (resolve-dependencies (make-package-catalog '()) 'invalid))

  (test-end "dependency resolver"))
