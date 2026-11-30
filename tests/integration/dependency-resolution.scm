(define-module (tests integration dependency-resolution)
  #:use-module (srfi srfi-64)
  #:use-module (forge dependency)
  #:use-module (forge package)
  #:use-module (forge version)
  #:use-module (tests support fixtures)
  #:export (run-tests))

(define (package-description package)
  (list (package-name package)
        (version->string (package-version package))))

(define (edge-description edge)
  (list (package-name (dependency-edge-source edge))
        (package-name (dependency-edge-target edge))
        (dependency-edge-kind edge)))

(define (run-tests)
  (test-begin "dependency resolution from recipes")

  (let* ((catalog
           (load-package-catalog
             (fixture-path "package-recipes" "dependency-resolution")))
         (root (car (package-catalog-find catalog "app")))
         (libraries (package-catalog-find catalog "library"))
         (plan (resolve-dependencies catalog root)))

    (test-equal "load both candidate versions from the recipes"
                '(("library" "2.0") ("library" "1.0"))
                (map package-description libraries))

    (test-equal "select compatible versions and build each dependency first"
                '(("core" "1.0")
                  ("library" "1.0")
                  ("compiler" "1.0")
                  ("app" "1.0"))
                (map package-description (build-plan-packages plan)))

    (test-equal "keep build and runtime edges from the recipes"
                '(("library" "core" runtime)
                  ("compiler" "core" runtime)
                  ("app" "library" runtime)
                  ("app" "compiler" build))
                (map edge-description (build-plan-edges plan))))

  (test-end "dependency resolution from recipes"))
