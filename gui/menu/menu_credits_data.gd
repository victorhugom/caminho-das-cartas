class_name MenuCreditsData
extends RefCounted
## Creditos do menu. Fonte: historico do repositorio (autores dos commits), addons presentes em `addons/`, o handoff de
## audio V07 e a ferramenta de desenvolvimento usada. As FUNCOES de cada pessoa sao as que o proprio projeto registra
## (direcao artistica/aprovacoes = Mateos, handoff de audio); qualquer ajuste de redacao/funcao e decisao da direcao.
## Texto de licenca de terceiros: ver os arquivos de cada addon (MIT etc.).

const SECTIONS: Array = [
	{"title": "Criação", "lines": ["Victor Hugo Marques", "Mateos Prestes"]},
	{"title": "Direção artística e aprovações", "lines": ["Mateos Prestes"]},
	{
		"title": "Áudio",
		"lines":
		["Efeitos e músicas gerados com ElevenLabs (direção sonora: Mateos Prestes)", "Integração: Claude Code"]
	},
	{
		"title": "Desenvolvimento assistido",
		"lines": ["Claude Code (Anthropic)", "ChatGPT (OpenAI): direção e geração do áudio, handoffs"]
	},
	{
		"title": "Tecnologia",
		"lines": ["Godot Engine 4.7", "Shaker · Virtual Joystick · gdUnit4 (addons de terceiros, licenças próprias)"]
	},
]
const FOOTER := "O Mistério das Cartas · Demo Alpha"


## Texto corrido (para o painel e para os testes).
static func as_text() -> String:
	var out := PackedStringArray()
	for section: Dictionary in SECTIONS:
		out.append(String(section["title"]).to_upper())
		for line: String in section["lines"]:
			out.append(line)
		out.append("")
	out.append(FOOTER)
	return "\n".join(out)
