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

(define (exact-runtime-dependency name version)
  (make-dependency name (version-exactly (string->version version)) 'runtime))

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

  (let* ((tool (test-package "tool" "1.0"))
         (root (test-package "app" "1.0"
                             (make-dependency "tool" (any-version) 'build #:as 'profile)
                             (runtime-dependency "tool")))
         (plan (resolve root tool))
         (edges (build-plan-edges plan)))
    (test-equal "different representations share one build step"
                (list tool root) (build-plan-packages plan))
    (test-equal "preserve each input representation and kind in declaration order"
                '((build profile) (runtime output))
                (map (lambda (edge)
                       (list (dependency-edge-kind edge)
                             (dependency-edge-representation edge)))
                     edges)))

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
    (test-equal "report an unavailable version required by a later branch"
                '(version-conflict ("app" "consumer" "lib"))
                (resolution-failure root lib-2 consumer)))

  (let* ((lib-1 (test-package "lib" "1.0"))
         (lib-2 (test-package "lib" "2.0"))
         (lib-3 (test-package "lib" "3.0"))
         (consumer-1 (test-package "first" "1.0"
                                   (exact-runtime-dependency "lib" "1.0")))
         (consumer-2 (test-package "second" "1.0"
                                   (exact-runtime-dependency "lib" "2.0")))
         (root (test-package "app" "1.0"
                             (runtime-dependency "first")
                             (runtime-dependency "second")
                             (exact-runtime-dependency "lib" "3.0")
                             (exact-runtime-dependency "lib" "1.0")))
         (plan (resolve root lib-2 consumer-2 lib-3 consumer-1 lib-1))
         (edges (build-plan-edges plan)))
    (test-equal "include all required versions exactly once in build order"
                (list lib-1 consumer-1 lib-2 consumer-2 lib-3 root)
                (build-plan-packages plan))
    (test-equal "bind each dependency to its requested package version"
                (list lib-1 lib-2 consumer-1 consumer-2 lib-3 lib-1)
                (map dependency-edge-target edges)))

  (let* ((base-1 (test-package "base" "1.0"))
         (base-2 (test-package "base" "2.0"))
         (tool-1 (test-package "tool" "1.0"))
         (tool-2 (test-package "tool" "2.0"))
         (choice-1 (test-package "choice" "1.0"
                                 (exact-runtime-dependency "base" "2.0")))
         (choice-2 (test-package "choice" "2.0"
                                 (exact-runtime-dependency "base" "2.0")
                                 (exact-runtime-dependency "tool" "2.0")))
         (root (test-package "app" "1.0"
                             (runtime-dependency "choice")
                             (exact-runtime-dependency "base" "1.0")
                             (exact-runtime-dependency "tool" "1.0")))
         (plan (resolve root choice-2 base-1 tool-2 choice-1 base-2 tool-1)))
    (test-equal "prefer one additional version over two even with an older choice"
                (list base-2 choice-1 base-1 tool-1 root)
                (build-plan-packages plan)))

  (let* ((old-library (test-package "lib" "1.0"))
         (root (test-package "lib" "2.0"
                             (exact-runtime-dependency "lib" "1.0")))
         (cyclic-library (test-package "lib" "1.0"
                                       (exact-runtime-dependency "lib" "2.0")))
         (catalog-root (test-package "lib" "2.0.0")))
    (test-equal "allow a package to depend on a different version of itself"
                (list old-library root)
                (build-plan-packages (resolve root old-library)))
    (test-equal "reject a cycle returning to the root through a different version"
                '(dependency-cycle ("lib" "lib" "lib"))
                (resolution-failure root cyclic-library catalog-root)))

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
