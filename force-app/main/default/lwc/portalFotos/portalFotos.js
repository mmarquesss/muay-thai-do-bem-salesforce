import { LightningElement } from "lwc";
import FOTOS from "@salesforce/resourceUrl/MTDB_Fotos_Historias";

// Fotos do Static Resource MTDB_Fotos_Historias: foto-01.jpg ... foto-42.jpg.
const TOTAL = 42;

/**
 * Carrossel de fotos da seção Histórias: desliza sozinho, em ordem sorteada a
 * cada visita. A lista é repetida duas vezes para o laço não ter emenda.
 */
export default class PortalFotos extends LightningElement {
  fotos = [];

  connectedCallback() {
    const numeros = Array.from({ length: TOTAL }, (_, i) => i + 1);
    // Fisher-Yates
    for (let i = numeros.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [numeros[i], numeros[j]] = [numeros[j], numeros[i]];
    }
    const item = (n, copia, i) => ({
      // As primeiras já carregam com a página; o resto, só perto de aparecer.
      carga: copia === "a" && i < 10 ? "eager" : "lazy",
      chave: `${copia}-${n}`,
      url: `${FOTOS}/foto-${String(n).padStart(2, "0")}.jpg`,
      // A segunda volta é só visual: fica fora da leitura de tela.
      alt: copia === "a" ? "Momento do Instituto Muay Thai do Bem" : "",
      oculto: copia === "b" ? "true" : null
    });
    this.fotos = [...numeros.map((n, i) => item(n, "a", i)), ...numeros.map((n, i) => item(n, "b", i))];
  }
}
