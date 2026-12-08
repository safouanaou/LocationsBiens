program LocationsBiens;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils, Interfaces, Forms, uDataModule, uOwnersForm, uPropertiesForm;
begin
 RequireDerivedFormResource := True;
 Application.Initialize;
 Application.CreateForm(TAppData, AppData);
 Application.CreateForm(TOwnersForm, OwnersForm);
 Application.CreateForm(TPropertiesForm, PropertiesForm);
 Application.Run;
end.
