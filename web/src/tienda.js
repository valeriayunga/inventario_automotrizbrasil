// Datos de la tienda para el encabezado de la cotización en PDF.
// Llena lo que falte entre las comillas; lo que quede vacío no se muestra.
export const TIENDA = {
  nombre: 'AUTOMOTRIZ BRASIL',
  ciudad: 'Loja',
  direccion: '',
  telefono: '',
  ruc: '',
  remitente: 'BYRON YUNGA', // quien envía las cajas (etiqueta de envío)
}

// Enlace de WhatsApp con el mensaje listo. Celulares de Ecuador (09…) van con el número;
// si no hay celular, WhatsApp deja elegir el contacto.
export function enlaceWhatsapp(telefono, texto) {
  const n = (telefono ?? '').replace(/\D/g, '')
  const cel = /^09\d{8}$/.test(n) ? '593' + n.slice(1) : /^5939\d{8}$/.test(n) ? n : ''
  return `https://wa.me/${cel}?text=${encodeURIComponent(texto)}`
}

// Cédula para mostrar: el RUC de persona (cédula + 001) se muestra sin el 001.
export const cedula = ruc => /^\d{10}001$/.test(ruc ?? '') ? ruc.slice(0, 10) : (ruc ?? '')
