{
  config,
  lib,
  pkgs,
  ...
}:

with lib;

let
  cfg = config.programs.xonsh;

  linesOrSource = types.submodule (
    { config, ... }:
    {
      options = {
        text = mkOption {
          type = types.lines;
          default = if config.source != null then builtins.readFile config.source else "";
          defaultText = literalExpression "if source is defined, the content of source, otherwise empty";
          description = ''
            Text of the xonshrc file.
            If unset then the source option will be preferred.
          '';
        };

        source = mkOption {
          type = types.nullOr types.path;
          default = null;
          description = ''
            Path of the xonshrc file to use.
            If the text option is set, it will be preferred.
          '';
        };
      };
    }
  );

  homeManagerSessionVars = "${config.home.profileDirectory}/etc/profile.d/hm-session-vars.sh";
in
{
  meta.maintainers = [ maintainers.inmaldrerah ];

  options.programs.xonsh = {
    enable = mkEnableOption "xonsh";

    package = mkPackageOption pkgs "xonsh" { };

    loadAllXontribs = mkOption {
      type = types.bool;
      default = true;
      description = "Whether to load all available xontribs";
    };

    xontribEnv = mkOption {
      type = types.package;
      internal = true;
      description = "Environment to load xontribs from";
    };

    extraPackages = mkOption {
      default = (ps: [ ]);
      type =
        with types;
        coercedTo (listOf lib.types.package) (v: (_: v)) (functionTo (listOf lib.types.package));
      description = "Add the specified extra packages to the xonsh package";
    };

    rcFiles = mkOption {
      type = types.attrsOf linesOrSource;
      default = { };
      example = literalExpression ''
        {
          "example.xsh".text = \'\'
            # Some code here
          \'\';
        }
      '';
      description = ''
        The run control file to be used for xonsh.

        See <https://xon.sh/xonshrc.html> for more information.
      '';
    };

    extraConfig = mkOption {
      type = types.lines;
      default = "";
      description = ''
        Additional configuration to add as a standalone xonshrc file.
      '';
    };
  };

  config = mkIf cfg.enable {
    home.packages = [ cfg.package ];

    programs.xonsh.xontribEnv = cfg.package.python.withPackages (
      ps: [ ps.xonsh ] ++ (cfg.extraPackages ps)
    );

    xdg.configFile = mkMerge [
      (listToAttrs (
        map (set: {
          name = "xonsh/rc.d/" + set.name;
          value.text = set.value.text;
        }) (filter (set: set.value.text != "") (attrsets.attrsToList cfg.rcFiles))
      ))
      {
        "xonsh/rc.d/user-extra.xsh".text = ''
          if $XONSH_INTERACTIVE:
            sys = __import__("sys")
            sys.path.insert(0, "${cfg.xontribEnv}/${cfg.xontribEnv.sitePackages}")
            if ${if cfg.loadAllXontribs then "True" else "False"}:
              xontribs = __import__("xonsh").xontribs
              xontribs.xontribs_load(xontribs.get_xontribs().keys())
          if p"${homeManagerSessionVars}".is_file():
            source-bash "${homeManagerSessionVars}"
        ''
        + cfg.extraConfig;
      }
    ];
  };
}
