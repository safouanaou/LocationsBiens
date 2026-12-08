program validation_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses {$IFDEF UNIX}cwstring,{$ENDIF} SysUtils, uValidation;
var N: Integer;
procedure Check(Ok: Boolean; const Name: string);
begin if not Ok then raise Exception.Create('FAIL '+Name); Inc(N); WriteLn('PASS ',Name); end;
procedure InvalidNumber(const S: string);
begin
 try DecimalValue(S,'Test',0,100); raise Exception.Create('accepted invalid number');
 except on E: EValidation do Check(True,'invalid number rejected'); end;
end;
begin
 N := 0;
 Check(DecimalValue('12,50','Prix',0,100)=12.5,'decimal comma');
 Check(DecimalValue('12.50','Prix',0,100)=12.5,'decimal point');
 Check(DecimalValue('','Pourcentage',0,100,True)=0,'blank optional percent');
 Check(DecimalValue('9999999999.99','Prix',0,9999999999.99)=9999999999.99,'price precision bound');
 InvalidNumber('abc'); InvalidNumber('-1'); InvalidNumber('1.001'); InvalidNumber('1,000.00');
 InvalidNumber('1e2'); InvalidNumber('NaN'); InvalidNumber('101'); InvalidNumber('');
 Check(RequiredText(' Émile ','Nom',5)='Émile','UTF-8 character count and trim');
 try RequiredText('   ','Nom',100); raise Exception.Create('accepted blank text');
 except on E: EValidation do Check(True,'blank text rejected'); end;
 try RequiredText('Émilie','Nom',5); raise Exception.Create('accepted oversized text');
 except on E: EValidation do Check(True,'oversized Unicode text rejected'); end;
 Check(PositiveId('123')=123,'positive id');
 try PositiveId('0'); raise Exception.Create('accepted zero id');
 except on E: EValidation do Check(True,'zero id rejected'); end;
 CheckPercentages(10,0); CheckPercentages(0,100); Check(True,'valid percentages');
 try CheckPercentages(10,5); raise Exception.Create('accepted dual direction');
 except on E: EValidation do Check(True,'dual direction rejected'); end;
 try CheckPercentages(0,0); raise Exception.Create('accepted no direction');
 except on E: EValidation do Check(True,'no direction rejected'); end;
 Check(LiteralPattern('100%_!')='%100!%!_!!%','literal LIKE escaping');
 WriteLn('PASS validation suite: ',N,' assertions');
end.
