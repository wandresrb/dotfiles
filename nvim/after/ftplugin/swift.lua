-- Swift indenta a 4, no a los 2 globales de options.lua.
--
-- No es preferencia: Xcode indenta a 4 y no tiene ajuste por-proyecto que lo
-- cambie (no se guarda nada en el .xcodeproj, usa su default global). En un
-- proyecto iOS abres Xcode sí o sí, así que cada archivo nuevo y cada
-- auto-indent suyo vuelve a salir a 4. Poner 2 aquí es pelearse con él en cada
-- commit.
--
-- Esto es solo lo que TÚ tecleas. Que swift-format formatee a 4 se configura
-- aparte, en el `.swift-format` de la raíz del proyecto: son dos ajustes
-- distintos y hay que mantenerlos de acuerdo.
vim.bo.shiftwidth = 4
vim.bo.tabstop = 4
vim.bo.softtabstop = 4
vim.bo.expandtab = true
