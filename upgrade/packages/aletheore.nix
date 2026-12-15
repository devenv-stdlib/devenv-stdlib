# Prebuilt wheel from PyPI. Several of aletheore's runtime dependencies are
# not in nixpkgs; they are packaged here as their upstream abi3 wheels (never
# compiled from source).
{ pkgs }:
let
  ps = pkgs.python3Packages;

  wheel =
    {
      pname,
      version,
      url,
      hash,
    }:
    ps.buildPythonPackage {
      inherit pname version;
      format = "wheel";
      src = pkgs.fetchurl { inherit url hash; };
      doCheck = false;
    };
in
ps.buildPythonPackage {
  pname = "aletheore";
  version = "0.9.22";
  format = "wheel";
  src = pkgs.fetchurl {
    url = "https://files.pythonhosted.org/packages/8e/0b/2f68bd2939336d2b8b906be136453f6be45d0d62277851a30fdd8d0ccce2/aletheore-0.9.22-py3-none-any.whl";
    hash = "sha256-KzAS15m60axT8XmCSS1YtTtzx4b/ro/8SOaIFoY63p0=";
  };
  doCheck = false;
  meta.mainProgram = "aletheore";
  # nixpkgs ships a newer anthropic than the wheel pins; it is API-compatible
  # for aletheore's use.
  pythonRelaxDeps = [ "anthropic" ];
  propagatedBuildInputs = [
    ps.anthropic
    ps.certifi
    ps.click
    ps.httpx
    ps.lancedb
    ps.mcp
    ps.networkx
    ps.openai
    ps.pyyaml
    ps.rich
    ps.tokenizers
    ps.tomli-w
    ps.tree-sitter
    ps.tree-sitter-javascript
    ps.tree-sitter-python
    ps.tree-sitter-rust
    ps.tree-sitter-typescript
    ps.typer
    ps.watchdog

    # tree-sitter grammar bindings missing from nixpkgs.
    (wheel {
      pname = "tree-sitter-c";
      version = "0.24.2";
      url = "https://files.pythonhosted.org/packages/e9/8c/0dfb88d726f8821d1c4c36042f092be974a800afd734307a595b8604190c/tree_sitter_c-0.24.2-cp310-abi3-manylinux1_x86_64.manylinux_2_28_x86_64.manylinux_2_5_x86_64.whl";
      hash = "sha256-UEHvZ+tozmvIuwsfjvOlWFzlI9rgx+7BCasGJ911rt4=";
    })
    (wheel {
      pname = "tree-sitter-c-sharp";
      version = "0.23.5";
      url = "https://files.pythonhosted.org/packages/41/5a/a8855cbb5bbab28adb29c2c7f0e7be5a9f1d21450c13b3c3e613190d9b8c/tree_sitter_c_sharp-0.23.5-cp310-abi3-manylinux1_x86_64.manylinux_2_28_x86_64.manylinux_2_5_x86_64.whl";
      hash = "sha256-qoingCBM0VPEwa4tWcZUzuFAIhL6DQaYI9bTQwFYdDg=";
    })
    (wheel {
      pname = "tree-sitter-cpp";
      version = "0.23.4";
      url = "https://files.pythonhosted.org/packages/6a/4d/23e390234d2acd351f5563b1079c515d7c1fe13ddb7392cee543be74dda3/tree_sitter_cpp-0.23.4-cp39-abi3-manylinux_2_17_x86_64.manylinux2014_x86_64.whl";
      hash = "sha256-dz0sr8CLvA+Zhof6M/QvN4waNxzbWChwxNE6uwYJJwY=";
    })
    (wheel {
      pname = "tree-sitter-go";
      version = "0.25.0";
      url = "https://files.pythonhosted.org/packages/86/fb/b30d63a08044115d8b8bd196c6c2ab4325fb8db5757249a4ef0563966e2e/tree_sitter_go-0.25.0-cp310-abi3-manylinux1_x86_64.manylinux_2_28_x86_64.manylinux_2_5_x86_64.whl";
      hash = "sha256-BLOzy0r/GOdOKNSbcWxvJMtx3f3WZ2iYfibk0PqBL3Q=";
    })
    (wheel {
      pname = "tree-sitter-java";
      version = "0.23.5";
      url = "https://files.pythonhosted.org/packages/29/09/e0d08f5c212062fd046db35c1015a2621c2631bc8b4aae5740d7adb276ad/tree_sitter_java-0.23.5-cp39-abi3-manylinux_2_5_x86_64.manylinux1_x86_64.manylinux_2_17_x86_64.manylinux2014_x86_64.whl";
      hash = "sha256-NwsgS5UAuEf20MWtWEBFgxzuaemj5Nh4U1055KfkxPE=";
    })
    (wheel {
      pname = "tree-sitter-kotlin";
      version = "1.1.0";
      url = "https://files.pythonhosted.org/packages/65/bd/0f3aac45eb88b6b3173ac9c23bc41d8865943cbbe1caaafc001cd1b73c90/tree_sitter_kotlin-1.1.0-cp39-abi3-manylinux_2_5_x86_64.manylinux1_x86_64.manylinux_2_17_x86_64.manylinux2014_x86_64.whl";
      hash = "sha256-mpKv4ktjTPkUxYEq8PXFMYSxwYvfbuVQXIOvrIH2v2w=";
    })
    (wheel {
      pname = "tree-sitter-php";
      version = "0.24.1";
      url = "https://files.pythonhosted.org/packages/9a/c6/fd863a7a779d0ab67688939eba0e08bff7b1ffe731288d3d3610df21217b/tree_sitter_php-0.24.1-cp310-abi3-manylinux2014_x86_64.manylinux_2_17_x86_64.manylinux_2_28_x86_64.whl";
      hash = "sha256-ehQEow8pckmKzgQLAClzi42sRdChKTLMuLYF65S6++Q=";
    })
    (wheel {
      pname = "tree-sitter-ruby";
      version = "0.23.1";
      url = "https://files.pythonhosted.org/packages/23/dd/1171b5dd25da10f768732a20fb62d2e3ae66e3b42329351f2ce5bf723abb/tree_sitter_ruby-0.23.1-cp39-abi3-manylinux_2_17_x86_64.manylinux2014_x86_64.whl";
      hash = "sha256-97zZOXK0yigDhW1P4PvQQSP/KcRZK7ufEqJ1KL0lI0E=";
    })
    (wheel {
      pname = "tree-sitter-swift";
      version = "0.7.4";
      url = "https://files.pythonhosted.org/packages/9c/d1/05bcef72968411fefb7d6a0a2ccfb5bb3d248600949fe01fb80c6c3db57a/tree_sitter_swift-0.7.4-cp38-abi3-manylinux1_x86_64.manylinux_2_28_x86_64.manylinux_2_5_x86_64.whl";
      hash = "sha256-0R0VpHnX07FMf8UmtNqrEHmV/spXUpNv7FxgzH+m/k0=";
    })

    # nixpkgs' sqlglot is older than aletheore's minimum (30); use the wheel.
    (wheel {
      pname = "sqlglot";
      version = "30.40.0";
      url = "https://files.pythonhosted.org/packages/50/d7/085597b003ca97e84a0471606de5238fbf1e29550f17dcac80aec693367f/sqlglot-30.40.0-py3-none-any.whl";
      hash = "sha256-UIuKZi42AgaxxVWfuiV28IFgOlQkjbiItiP02PibVhc=";
    })

    # PyPI `python-toon` (top-level module `toon`). nixpkgs only ships
    # `toon-format`, whose encoder raises NotImplementedError.
    (wheel {
      pname = "python-toon";
      version = "0.1.3";
      url = "https://files.pythonhosted.org/packages/26/a4/2f2def0378b44f913d2d6cb3bc5b1a15267b363937ab1cb9afb07ce2313c/python_toon-0.1.3-py3-none-any.whl";
      hash = "sha256-onsO5Kcp5zDRA30KY+uLNEs+Wibj3JoXMGe2wxqGjuY=";
    })
  ];
}
