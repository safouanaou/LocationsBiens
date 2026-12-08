unit uPropertiesForm;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Forms, Controls, StdCtrls, DBGrids, DBCtrls, DB,
 Dialogs, uDataModule, uValidation;
type
 TPropertiesForm = class(TForm)
  btnConnect, btnAfficher, btnNouveauPrix, btnOpenOwners, btnRefresh: TButton;
  lblTitle, lblConnectionStatus, lblCommune, lblDetailId, lblDetailGenre,
   lblDetailCommune, lblDetailPrix, lblDetailSuperficie, lblPricePropertyId,
   lblIncreasePercent, lblDecreasePercent, lblAverage, lblHelp: TLabel;
  grdProperties: TDBGrid;
  navProperties: TDBNavigator;
  dsProperties: TDataSource;
  cmbCommune: TComboBox;
  edtDetailId, edtDetailGenre, edtDetailCommune, edtDetailPrix, edtDetailSuperficie: TEdit;
  edtPricePropertyId, edtIncreasePercent, edtDecreasePercent, edtAveragePrice: TEdit;
  procedure FormCreate(Sender: TObject);
  procedure FormClose(Sender: TObject; var CloseAction: TCloseAction);
  procedure ConnectClick(Sender: TObject);
  procedure CommuneChange(Sender: TObject);
  procedure AfficherClick(Sender: TObject);
  procedure NouveauPrixClick(Sender: TObject);
  procedure OpenOwnersClick(Sender: TObject);
  procedure RefreshClick(Sender: TObject);
  procedure PropertySelectionChanged(Sender: TObject; Field: TField);
 private
  FUpdating: Boolean;
  FDisplayedPropertyId: LongInt;
  procedure ClearDetails(ClearPriceInputs: Boolean = False);
  procedure ShowDetails(NotifyEmpty: Boolean);
  procedure SyncDisplayedDetails;
 public
  procedure SyncState;
 end;
var PropertiesForm: TPropertiesForm;
implementation
uses uOwnersForm;
{$R *.lfm}
procedure TPropertiesForm.FormCreate(Sender: TObject);
begin
 dsProperties.DataSet := AppData.Properties;
 dsProperties.AutoEdit := False;
 navProperties.ConfirmDelete := False;
 SyncState;
end;
procedure TPropertiesForm.SyncState;
var I: Integer; C: Boolean;
begin
 C := AppData.Session.Connected;
 if C then lblConnectionStatus.Caption := 'Connecté'
 else lblConnectionStatus.Caption := 'Non-connecté';
 grdProperties.Enabled := C; navProperties.Enabled := C; cmbCommune.Enabled := C;
 btnAfficher.Enabled := C; btnNouveauPrix.Enabled := C; btnRefresh.Enabled := C;
 FUpdating := True;
 try
  cmbCommune.Items.Clear; cmbCommune.Items.Add('(Toutes)');
  cmbCommune.Items.AddStrings(AppData.Communes);
  I := AppData.Communes.IndexOf(AppData.CommuneFilter);
  cmbCommune.ItemIndex := I+1;
  edtAveragePrice.Text := AppData.AverageText;
 finally FUpdating := False; end;
 if not C then ClearDetails(True)
 else SyncDisplayedDetails;
end;
procedure TPropertiesForm.ConnectClick(Sender: TObject);
begin AppData.Connect; end;
procedure TPropertiesForm.CommuneChange(Sender: TObject);
begin
 if FUpdating then Exit;
 try
  AppData.RequireBrowse;
  if cmbCommune.ItemIndex <= 0 then AppData.FilterProperties('')
  else AppData.FilterProperties(cmbCommune.Text);
  AppData.Session.Commit;
 except
  FUpdating := True;
  try cmbCommune.ItemIndex := AppData.Communes.IndexOf(AppData.CommuneFilter)+1;
  finally FUpdating := False; end;
  raise;
 end;
 SyncDisplayedDetails;
end;
procedure TPropertiesForm.ClearDetails(ClearPriceInputs: Boolean);
begin
 FDisplayedPropertyId := 0;
 edtDetailId.Clear; edtDetailGenre.Clear; edtDetailCommune.Clear;
 edtDetailPrix.Clear; edtDetailSuperficie.Clear;
 if ClearPriceInputs then begin
  edtPricePropertyId.Clear; edtIncreasePercent.Clear; edtDecreasePercent.Clear;
 end;
end;
procedure TPropertiesForm.SyncDisplayedDetails;
begin
 if (FDisplayedPropertyId > 0) and AppData.Properties.Active and not AppData.Properties.IsEmpty and
    (AppData.Properties.FieldByName('id_bien').AsInteger = FDisplayedPropertyId) then begin
  edtDetailId.Text := AppData.Properties.FieldByName('id_bien').AsString;
  edtDetailGenre.Text := AppData.Properties.FieldByName('genre').AsString;
  edtDetailCommune.Text := AppData.Properties.FieldByName('commune').AsString;
  edtDetailPrix.Text := AppData.Properties.FieldByName('prix').DisplayText;
  edtDetailSuperficie.Text := AppData.Properties.FieldByName('superficie').DisplayText;
 end else
  ClearDetails(False);
end;
procedure TPropertiesForm.ShowDetails(NotifyEmpty: Boolean);
begin
 if not AppData.Properties.Active or AppData.Properties.IsEmpty then begin
  ClearDetails(False);
  if NotifyEmpty then raise EValidation.Create('Aucun bien sélectionné.');
  Exit;
 end;
 FDisplayedPropertyId := AppData.Properties.FieldByName('id_bien').AsInteger;
 edtDetailId.Text := AppData.Properties.FieldByName('id_bien').AsString;
 edtDetailGenre.Text := AppData.Properties.FieldByName('genre').AsString;
 edtDetailCommune.Text := AppData.Properties.FieldByName('commune').AsString;
 edtDetailPrix.Text := AppData.Properties.FieldByName('prix').DisplayText;
 edtDetailSuperficie.Text := AppData.Properties.FieldByName('superficie').DisplayText;
 edtPricePropertyId.Text := edtDetailId.Text;
end;
procedure TPropertiesForm.AfficherClick(Sender: TObject);
begin AppData.RequireBrowse; ShowDetails(True); end;
procedure TPropertiesForm.PropertySelectionChanged(Sender: TObject; Field: TField);
begin
 // Les détails se remplissent sur clic Afficher ; on actualise seulement le bien déjà affiché ou on efface.
 SyncDisplayedDetails;
end;
procedure TPropertiesForm.NouveauPrixClick(Sender: TObject);
var Id: LongInt; Increase, Decrease: Currency;
begin
 AppData.RequireBrowse;
 Id := PositiveId(edtPricePropertyId.Text);
 Increase := DecimalValue(edtIncreasePercent.Text,'Augmentation',0,99999.99,True);
 Decrease := DecimalValue(edtDecreasePercent.Text,'Diminution',0,100,True);
 CheckPercentages(Increase,Decrease);
 AppData.AdjustPrice(Id,Increase,Decrease);
 SyncDisplayedDetails;
 edtIncreasePercent.Clear; edtDecreasePercent.Clear;
end;
procedure TPropertiesForm.OpenOwnersClick(Sender: TObject);
begin OwnersForm.Show; OwnersForm.BringToFront; end;
procedure TPropertiesForm.RefreshClick(Sender: TObject);
begin AppData.RefreshAll; end;
procedure TPropertiesForm.FormClose(Sender: TObject; var CloseAction: TCloseAction);
begin CloseAction := caHide; end;
end.
