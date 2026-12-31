# Añadir un modelo de dispositivo

Una carpeta por modelo, con la imagen y un `device.json`:

```json
{
  "models": ["b034"],
  "image": "image.png",
  "width": 894,
  "height": 507,
  "canvas": { "x": -100, "y": -200, "w": 1290, "h": 850 },
  "zones": [
    { "cid": "0x0053", "x": 583, "y": 193, "w": 90, "h": 38, "rotation": -30,
      "line": [[925, 192], [674, 205]] }
  ]
}
```

- `models`: PIDs en hexadecimal con los que se identifica el modelo. Los
  comunica el propio dispositivo (feature `0x0003`), sea cual sea la conexión.
- `image`: PNG, JPEG o SVG, con fondo transparente si puede ser.
- `width` / `height`: sistema de coordenadas de todo lo demás. Lo normal es
  usar el tamaño de la imagen en píxeles.
- `canvas` (opcional): área total, con margen alrededor de la imagen para las
  etiquetas. El origen es la esquina de la imagen, así que admite negativos.
- `zones`: rectángulo clicable de cada control; `x`/`y` es la esquina superior
  izquierda antes de aplicar `rotation` (grados, opcional) sobre su centro.
  `cid` es el identificador que muestra `mousa-probe --controls`, o
  `thumb_wheel` para la rueda horizontal.
- `line` (opcional): añade una etiqueta con flecha. Son los puntos del trazo:
  el primero nace en la etiqueta y el último es la punta (dos para una recta).

El primer control de `zones` aparece ya seleccionado.

Los controles sin zona aparecen como botones debajo de la imagen, y un modelo
sin carpeta se configura igual, pero sin imagen.

Para probar sin recompilar, deja la carpeta en
`~/.local/share/mousa/devices/<modelo>/`: tiene prioridad sobre la incluida.
Para incluirla en la aplicación, añádela a `data/mousa.gresource.xml`.
