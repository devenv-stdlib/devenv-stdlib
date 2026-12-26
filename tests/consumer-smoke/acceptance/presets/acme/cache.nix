# #217: the documented mr-boxington workflow.
{ tools, ... }:
{
  categoryPolicy = false;
  tools = [ tools.cache.mr-boxington ];
  exportTasks = [
    {
      tool = tools.cache.mr-boxington;
      only = [ "doctor" ];
    }
  ];
  workflows = [
    {
      around = "rust:build";
      before = [ "mr-boxington:doctor" ];
      after = [ "mr-boxington:gc" ];
    }
  ];
}
