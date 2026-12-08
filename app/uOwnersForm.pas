unit uOwnersForm;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Forms, Controls, StdCtrls, DBGrids, DBCtrls, DB,
 Dialogs, uDataModule, uValidation;
type
 TOwnersForm = class(TForm)
  btnConnect, btnOwnerAdd, btnOwnerDelete, btnSearch, btnClearSearch,
   btnOpenProperties, btnRefresh: TButton;
  lblTitle, lblConnectionStatus, lblOwnerId, lblOwnerNom, lblOwnerPrenom,
   lblOwnerDomicile, lblJoinTitle, lblSearchNom, lblSearchDomicile,
   lblSearchCommune, lblSearchPrix, lblSearchSuperficie, lblHelp: TLabel;
  grdOwners, grdSearchResults: TDBGrid;
  dsOwners, dsSearch: TDataSource;
  navOwners: TDBNavigator;
  edtOwnerId, edtOwnerNom, edtOwnerPrenom, edtOwnerDomicile: TEdit;
  edtSearchNom, edtSearchDomicile, edtSearchCommune, edtSearchPrix, edtSearchSuperficie: TEdit;
  procedure FormCreate(Sender: TObject);
  procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
  procedure ConnectClick(Sender: TObject);
  procedure OwnerAddClick(Sender: TObject);
  procedure OwnerDeleteClick(Sender: TObject);
  procedure OwnerFieldEdited(Sender: TObject);
  procedure SearchClick(Sender: TObject);
  procedure ClearSearchClick(Sender: TObject);
  procedure OpenPropertiesClick(Sender: TObject);
  procedure RefreshClick(Sender: TObject);
  procedure OwnerSelectionChanged(Sender: TObject; Field: TField);
 private
  FUpdating: Boolean;
 public
  procedure SyncState(Sender: TObject);
  procedure HandleException(Sender: TObject; E: Exception);
  function ConfirmOwner(Id, PropertiesCount, RentalsCount: LongInt): Boolean;
  function ConfirmProperty(Id: LongInt): Boolean;
 end;
var OwnersForm: TOwnersForm;
implementation
uses uPropertiesForm;
{$R *.lfm}
procedure TOwnersForm.FormCreate(Sender: TObject);
begin
 dsOwners.DataSet := AppData.Owners;
 dsSearch.DataSet := AppData.Search;
 dsOwners.AutoEdit := False;
 dsSearch.AutoEdit := False;
 AppData.OnChanged := @SyncState;
 AppData.ConfirmOwnerDelete := @ConfirmOwner;
 AppData.ConfirmPropertyDelete := @ConfirmProperty;
 Application.OnException := @HandleException;
 navOwners.ConfirmDelete := False; // Confirmation unique dans BeforeDelete.
 SyncState(Self);
end;
procedure TOwnersForm.SyncState(Sender: TObject);
var C: Boolean;
begin
 C := AppData.Session.Connected;
 if C then lblConnectionStatus.Caption := 'Connecté'
 else lblConnectionStatus.Caption := 'Non-connecté';
 grdOwners.Enabled := C; navOwners.Enabled := C; grdSearchResults.Enabled := C;
 btnOwnerAdd.Enabled := C; btnOwnerDelete.Enabled := C;
 btnSearch.Enabled := C; btnClearSearch.Enabled := C; btnRefresh.Enabled := C;
 if Assigned(PropertiesForm) then PropertiesForm.SyncState;
end;
procedure TOwnersForm.HandleException(Sender: TObject; E: Exception);
var Msg: string;
begin
 if E is EAbort then Exit;
 Msg := AppData.Session.SafeError(E);
 try AppData.Recover(E); except { Une perte réseau peut aussi empêcher ROLLBACK. } end;
 SyncState(Self);
 MessageDlg('LocationsBiens',Msg,mtError,[mbOK],0);
end;
procedure TOwnersForm.ConnectClick(Sender: TObject);
begin AppData.Connect; end;
procedure TOwnersForm.OwnerAddClick(Sender: TObject);
begin AppData.AddOwner(edtOwnerNom.Text,edtOwnerPrenom.Text,edtOwnerDomicile.Text); end;
procedure TOwnersForm.OwnerDeleteClick(Sender: TObject);
var Id: LongInt;
begin
 Id := AppData.ResolveOwner(edtOwnerId.Text,edtOwnerNom.Text,edtOwnerPrenom.Text,edtOwnerDomicile.Text);
 AppData.DeleteOwner(Id);
end;
function TOwnersForm.ConfirmOwner(Id, PropertiesCount, RentalsCount: LongInt): Boolean;
begin
 Result := MessageDlg('Suppression physique',Format(
  'Supprimer le propriétaire n° %d ?'+LineEnding+
  'Au dernier comptage : %d bien(s) et %d location(s).'+LineEnding+
  'Tous ses biens et leurs locations seront définitivement supprimés par la base.',
  [Id,PropertiesCount,RentalsCount]),mtConfirmation,[mbYes,mbNo],0)=mrYes;
end;
function TOwnersForm.ConfirmProperty(Id: LongInt): Boolean;
begin
 Result := MessageDlg('Suppression physique',Format(
  'Supprimer le bien n° %d et toutes ses locations ?',[Id]),mtConfirmation,[mbYes,mbNo],0)=mrYes;
end;
procedure TOwnersForm.OwnerFieldEdited(Sender: TObject);
begin
 if not FUpdating then edtOwnerId.Clear;
end;
procedure TOwnersForm.OwnerSelectionChanged(Sender: TObject; Field: TField);
begin
 FUpdating := True;
 try
  if AppData.Owners.Active and not AppData.Owners.IsEmpty then begin
   edtOwnerId.Text := AppData.Owners.FieldByName('id_proprietaire').AsString;
   edtOwnerNom.Text := AppData.Owners.FieldByName('nom').AsString;
   edtOwnerPrenom.Text := AppData.Owners.FieldByName('prenom').AsString;
   edtOwnerDomicile.Text := AppData.Owners.FieldByName('domicile').AsString;
  end else begin
   edtOwnerId.Clear; edtOwnerNom.Clear; edtOwnerPrenom.Clear; edtOwnerDomicile.Clear;
  end;
 finally FUpdating := False; end;
end;
procedure TOwnersForm.SearchClick(Sender: TObject);
var P, S: string;
begin
 AppData.RequireBrowse;
 P := Trim(edtSearchPrix.Text); S := Trim(edtSearchSuperficie.Text);
 // Ne pas conserver un filtre invalide qui ferait échouer tous les rafraîchissements.
 if P <> '' then DecimalValue(P,'Prix',0,9999999999.99);
 if S <> '' then DecimalValue(S,'Superficie',0.01,99999999.99);
 AppData.SearchNom := edtSearchNom.Text;
 AppData.SearchDomicile := edtSearchDomicile.Text;
 AppData.SearchCommune := edtSearchCommune.Text;
 AppData.SearchPrix := P;
 AppData.SearchSurface := S;
 AppData.RefreshSearch;
 AppData.Session.Commit;
end;
procedure TOwnersForm.ClearSearchClick(Sender: TObject);
begin
 AppData.RequireBrowse;
 edtSearchNom.Clear; edtSearchDomicile.Clear; edtSearchCommune.Clear;
 edtSearchPrix.Clear; edtSearchSuperficie.Clear;
 SearchClick(Sender);
end;
procedure TOwnersForm.OpenPropertiesClick(Sender: TObject);
begin PropertiesForm.Show; PropertiesForm.BringToFront; end;
procedure TOwnersForm.RefreshClick(Sender: TObject);
begin AppData.RefreshAll; end;
procedure TOwnersForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
 CanClose := True;
 if (AppData.Owners.State in [dsEdit,dsInsert]) or (AppData.Properties.State in [dsEdit,dsInsert]) then begin
  CanClose := MessageDlg('Fermer','Abandonner les modifications non validées ?',mtConfirmation,[mbYes,mbNo],0)=mrYes;
  if CanClose then begin AppData.Owners.Cancel; AppData.Properties.Cancel; end;
 end;
 if CanClose then AppData.Disconnect;
end;
end.
