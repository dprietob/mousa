# Añadir un modelo de dispositivo

Una carpeta por modelo, con la imagen y un `device.json`:

```json
{
  "models": ["b034"],
  "image": "image.png",
  "width": 729,
  "height": 1000,
  "canvas": { "x": -270, "y": -40, "w": 1190, "h": 1050 },
  "zones": [
    { "cid": "0x0053", "x": 291, "y": 628,
      "callout": { "x": 286, "y": 751, "side": "right" } }
  ]
}
```

- `models`: PIDs en hexadecimal con los que se identifica el modelo. Los
  comunica el propio dispositivo (feature `0x0003`), sea cual sea la conexión.
- `image`: PNG, JPEG o SVG, con fondo transparente si puede ser.
- `width` / `height`: sistema de coordenadas de todo lo demás. Lo normal es
  usar el tamaño de la imagen en píxeles.
- `canvas` (opcional): área total, con margen alrededor de la imagen para los
  carteles. El origen es la esquina de la imagen, así que admite negativos.
- `zones`: un elemento por control. Con `w` y `h` es un rectángulo clicable y
  `x`/`y` su esquina superior izquierda; sin ellos, un aro centrado en `x`/`y`.
  `cid` es el identificador que muestra `mousa-probe --controls`, o
  `thumb_wheel` para la rueda horizontal.
- `callout` (opcional): cartel con el nombre y la acción. `x`/`y` es el centro
  de su borde más cercano al control y `side` (`left` o `right`), hacia dónde
  se extiende. Su tamaño no cambia con el de la imagen.

El primer control de `zones` aparece ya seleccionado.

Los controles sin zona aparecen como botones debajo de la imagen, y un modelo
sin carpeta se configura igual, pero sin imagen.

Para probar sin recompilar, deja la carpeta en
`~/.local/share/mousa/devices/<modelo>/`: tiene prioridad sobre la incluida.
Para incluirla en la aplicación, añádela a `data/mousa.gresource.xml`.
