# -*- coding: utf-8 -*-
"""Extrai ppReports auxiliares (TV8, NFC-e gerencial) do v36 para units Jurunense."""
from __future__ import annotations

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "conversor-dfm"))
import dfmparse  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "docs", "Rotina2030_v36-main")
OUT = os.path.join(os.path.dirname(__file__), "..", "src", "ui")


def limpar_eventos(o: dfmparse.Obj) -> None:
    for x in o.walk():
        x.props = [
            (k, v)
            for k, v in x.props
            if not k.startswith("On") and k not in ("BeforePrint", "AfterPrint")
        ]
        # pipelines não podem apontar para OraQuery removida
        if x.cls == "TppDBPipeline":
            x.props = [(k, v) for k, v in x.props if k != "DataSource"]
        if x.cls == "TDataSource":
            ds = x.getv("DataSet")
            if ds and (ds.startswith("qry") or ds.startswith("cds")):
                x.props = [(k, v) for k, v in x.props if k != "DataSet"]


def extrair(src: str, keeps: list[str], out_name: str, form_name: str, form_cls: str) -> None:
    raiz = dfmparse.parse(open(src, encoding="latin-1").read())
    keep = set(keeps)
    kids = [c for c in raiz.children if c.name in keep]
    f = dfmparse.Obj("object", form_name, form_cls)
    f.setp("Caption", "'Reports'")
    f.setp("Visible", "False")
    f.setp("BorderStyle", "bsNone")
    f.setp("ClientWidth", "80")
    f.setp("ClientHeight", "40")
    f.setp("OldCreateOrder", "True")
    f.children = kids
    limpar_eventos(f)
    path = os.path.join(OUT, out_name)
    open(path, "w", encoding="latin-1", newline="\n").write(
        "\n".join(dfmparse.dump(f)) + "\n"
    )
    print(out_name, [c.name + ":" + (c.cls or "?") for c in kids], os.path.getsize(path))


def main() -> None:
    va = os.path.join(ROOT, "fVendaAssistida.dfm")
    extrair(
        va,
        [
            "ppRelatorioTV8",
            "ppRelatorioTV8A4",
            "ppDBPipeline1",
            "ppDBPipeline2",
            "dtsRelPedidoTV8",
            "dtsItensTV8",
        ],
        "uPDV.UI.ReportsTV8.dfm",
        "FrmReportsTV8",
        "TFrmReportsTV8",
    )
    prin = os.path.join(ROOT, "Unt00001.dfm")
    extrair(
        prin,
        ["ppRelatoriosNFCE", "ppRelatoriosA4NFCE"],
        "uPDV.UI.ReportsNFCe.dfm",
        "FrmReportsNFCe",
        "TFrmReportsNFCe",
    )


if __name__ == "__main__":
    main()
