# Exportação iOS

O workflow `ios-unsigned.yml` roda em macOS porque a exportação iOS do Godot depende do Xcode. O projeto deve conter um preset chamado `iOS` em `export_presets.cfg`. O job usa `CODE_SIGNING_ALLOWED=NO` e `CODE_SIGNING_REQUIRED=NO` para produzir um `.app` não assinado e o empacota como `.ipa` de teste.

O artefato não é instalável diretamente em um iPhone sem assinatura, provisionamento e instalação por uma ferramenta compatível. O job pode falhar se a versão do Godot instalada pelo Homebrew não trouxer o template iOS correspondente ou se o preset não estiver configurado no repositório.
