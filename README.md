# Alarma de caída

Vigilante externo de disponibilidad. Cada 5 minutos comprueba que tres direcciones públicas
respondan. Si alguna deja de responder, abre un aviso en la pestaña **Issues** y la corrida queda
en rojo; cuando todo vuelve a responder, cierra el aviso con un comentario.

## Qué revisa

| Nombre | Dirección |
|---|---|
| Web | `https://adker.com.co/api/health` |
| API | `https://api.adker.com.co/api/v1/health` |
| AI Marketing | `https://ai.adker.com.co/healthz/` |

Antes de avisar reintenta tres veces, con 20 segundos entre intentos, para no alertar por un
parpadeo.

## Cómo probar el aviso

**Actions → Alarma de caída → Run workflow** y, en el campo de prueba, pegar una dirección que no
exista. La corrida termina en rojo y se abre un aviso marcado como PRUEBA. La siguiente revisión
normal lo cierra sola.

## Cómo pausarla durante un mantenimiento

**Actions → Alarma de caída → ⋯ → Disable workflow.** Al terminar: **Enable workflow.** Mientras
está en pausa no avisa de nada.

## Qué no contiene

Ninguna contraseña, llave ni dato interno: solo visita páginas públicas de salud.
