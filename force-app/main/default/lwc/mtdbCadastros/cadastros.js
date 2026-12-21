/**
 * Cadastros disponíveis na aba "Cadastros" do MTDB Console. Cada item vira uma
 * aba com um formulário nativo (lightning-record-edit-form): FLS, regras de
 * validação e duplicatas do Salesforce valem sem código extra.
 */
export const CADASTROS = [
  {
    chave: "doador",
    rotulo: "Doador pessoa física",
    descricao:
      "Quem doa como pessoa física. O consentimento LGPD é obrigatório para contato.",
    objeto: "Contact",
    recordType: "Doador_PF",
    campos: [
      "FirstName",
      "LastName",
      "Email",
      "MobilePhone",
      "CPF__c",
      "Consentimento_LGPD__c",
      "Consentimento_Origem__c"
    ]
  },
  {
    chave: "voluntario",
    rotulo: "Voluntário",
    descricao:
      "Pessoa que doa tempo: professores convidados, mentores, apoio em eventos.",
    objeto: "Contact",
    recordType: "Voluntario",
    campos: [
      "FirstName",
      "LastName",
      "Email",
      "MobilePhone",
      "CPF__c",
      "Nucleo__c",
      "Areas_Atuacao__c",
      "Nucleos_Atuacao__c"
    ]
  },
  {
    chave: "empresa",
    rotulo: "Empresa parceira",
    descricao: "Empresa que apoia com recurso, material, serviço ou espaço.",
    objeto: "Account",
    recordType: "Empresa_Parceira",
    campos: [
      "Name",
      "CNPJ__c",
      "Tipo_Contribuicao__c",
      "Vigencia_Inicio__c",
      "Vigencia_Fim__c",
      "Contrapartida__c"
    ]
  },
  {
    chave: "financiadora",
    rotulo: "Organização financiadora",
    descricao:
      "Instituto, fundação ou órgão que financia por edital, convênio ou lei de incentivo.",
    objeto: "Account",
    recordType: "Organizacao_Financiadora",
    campos: [
      "Name",
      "CNPJ__c",
      "Vigencia_Inicio__c",
      "Vigencia_Fim__c",
      "Contrapartida__c"
    ]
  },
  {
    chave: "doacao",
    rotulo: "Doação financeira",
    descricao:
      "Dinheiro (Pix, transferência, evento). Só conta no caixa quando estiver Recebida. Se o doador escreveu o código HIS-xxxxx no Pix, ligue a doação à história do caso.",
    objeto: "Opportunity",
    recordType: "Doacao_Financeira",
    campos: [
      "Name",
      "AccountId",
      "Amount",
      "StageName",
      "CloseDate",
      "CampaignId",
      "Historia__c",
      "Forma_Recebimento__c",
      "Data_Recebimento__c",
      "Comprovante__c"
    ]
  },
  {
    chave: "especie",
    rotulo: "Doação em material",
    descricao:
      "Kit, camiseta, equipamento. Valor estimado à parte, nunca no total financeiro.",
    objeto: "Opportunity",
    recordType: "Doacao_Material",
    campos: [
      "Name",
      "AccountId",
      "Valor_Estimado_Especie__c",
      "StageName",
      "CloseDate",
      "CampaignId",
      "Data_Recebimento__c",
      "Forma_Recebimento__c"
    ]
  },
  {
    chave: "servico",
    rotulo: "Doação de serviço",
    descricao: "Horas de serviço profissional doadas. Valor estimado à parte.",
    objeto: "Opportunity",
    recordType: "Doacao_Servico",
    campos: [
      "Name",
      "AccountId",
      "Valor_Estimado_Especie__c",
      "StageName",
      "CloseDate",
      "CampaignId",
      "Data_Recebimento__c",
      "Forma_Recebimento__c"
    ]
  },
  {
    chave: "horas",
    rotulo: "Horas de voluntariado",
    descricao:
      'Lançamento da equipe. Horas registradas pelo voluntário no portal chegam como Pendente: aprove na lista "Pendentes de aprovação" da aba Horas de voluntariado.',
    objeto: "Hora_Voluntariado__c",
    campos: [
      "Voluntario__c",
      "Data__c",
      "Horas__c",
      "Atividade__c",
      "Nucleo__c",
      "Status__c",
      "Origem__c"
    ]
  },
  {
    chave: "graduacao",
    rotulo: "Graduação CBMT",
    descricao: "Exame de graduação do jovem na trilha Iniciante → Professor.",
    objeto: "Graduacao_CBMT__c",
    campos: [
      "Contato__c",
      "Nivel__c",
      "Data_Exame__c",
      "Resultado__c",
      "Instrutor_Avaliador__c",
      "Observacoes__c"
    ]
  },
  {
    chave: "saude",
    rotulo: "Necessidade de saúde",
    descricao:
      "Dado sensível (LGPD art. 11 + ECA). Só aparece para quem tem o acesso de saúde.",
    objeto: "NecessidadeSaude__c",
    campos: [
      "Jovem__c",
      "Tipo__c",
      "Gravidade__c",
      "Status__c",
      "Data_Identificacao__c",
      "Descricao__c"
    ]
  }
];