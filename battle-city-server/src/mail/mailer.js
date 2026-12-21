import nodemailer from 'nodemailer';
import { config } from '../config.js';

let transporter = null;

function getTransporter() {
  if (transporter) return transporter;

  if (config.mail.transport === 'gmail') {
    transporter = nodemailer.createTransport({
      service: 'gmail',
      auth: {
        user: config.mail.gmail.user,
        pass: config.mail.gmail.pass,
      },
    });
  } else if (config.mail.transport === 'ses' || config.mail.transport === 'smtp') {
    transporter = nodemailer.createTransport({
      host: config.mail.smtp.host,
      port: config.mail.smtp.port,
      secure: config.mail.smtp.port === 465,
      auth: config.mail.smtp.user
        ? { user: config.mail.smtp.user, pass: config.mail.smtp.pass }
        : undefined,
    });
  } else {
    // Development: stream transport that just logs the message.
    transporter = nodemailer.createTransport({ jsonTransport: true });
  }
  return transporter;
}

export async function sendMail({ to, subject, text, html }) {
  const t = getTransporter();
  const info = await t.sendMail({
    from: config.mail.from,
    to,
    subject,
    text,
    html,
  });

  if (config.mail.transport === 'console') {
    console.log('\n[mail] --- outgoing email (console transport) ---');
    console.log(`[mail] to: ${to}`);
    console.log(`[mail] subject: ${subject}`);
    console.log(`[mail] text:\n${text}`);
    console.log('[mail] ---------------------------------------------\n');
  }
  return info;
}

// Code-based verification email (6-digit code the user types into the game).
export async function sendVerificationCodeEmail(to, username, code) {
  const subject = 'Battle City - Email Doğrulama';
  const text =
    `Merhaba ${username}!\n\n` +
    `Battle City hesabını doğrulamak için kodun: ${code}\n\n` +
    `Bu kod 24 saat geçerlidir. Bu işlemi sen yapmadıysan bu e-postayı yok sayabilirsin.`;
  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
      <h2 style="color: #2c3e50; text-align: center;">🎮 Battle City</h2>
      <div style="background-color: #ecf0f1; padding: 20px; border-radius: 10px;">
        <h3 style="color: #34495e;">Merhaba ${username}!</h3>
        <p>Battle City oyununda hesabınızı doğrulamak için aşağıdaki kodu kullanın:</p>
        <div style="background-color: #3498db; color: white; padding: 15px; text-align: center; border-radius: 5px; font-size: 24px; font-weight: bold; letter-spacing: 5px; margin: 20px 0;">
          ${code}
        </div>
        <p style="color: #7f8c8d; font-size: 14px;">
          Bu kod 24 saat geçerlidir. Eğer bu işlemi siz yapmadıysanız, bu emaili görmezden gelebilirsiniz.
        </p>
      </div>
      <p style="text-align: center; color: #95a5a6; font-size: 12px; margin-top: 20px;">
        © 2024 Battle City. Tüm hakları saklıdır.
      </p>
    </div>`;
  return sendMail({ to, subject, text, html });
}

// Code-based password reset email (6-digit code typed inside the game).
export async function sendPasswordResetCodeEmail(to, username, code) {
  const subject = 'Battle City - Şifre Sıfırlama';
  const text =
    `Merhaba ${username}!\n\n` +
    `Battle City şifreni sıfırlamak için kodun: ${code}\n\n` +
    `Bu kod 1 saat geçerlidir. Bu işlemi sen yapmadıysan bu e-postayı yok sayabilirsin.`;
  const html = `
    <div style="font-family: Arial, sans-serif; max-width: 600px; margin: 0 auto;">
      <h2 style="color: #2c3e50; text-align: center;">🎮 Battle City</h2>
      <div style="background-color: #ecf0f1; padding: 20px; border-radius: 10px;">
        <h3 style="color: #34495e;">Merhaba ${username}!</h3>
        <p>Şifreni sıfırlamak için aşağıdaki kodu oyuna gir:</p>
        <div style="background-color: #e67e22; color: white; padding: 15px; text-align: center; border-radius: 5px; font-size: 24px; font-weight: bold; letter-spacing: 5px; margin: 20px 0;">
          ${code}
        </div>
        <p style="color: #7f8c8d; font-size: 14px;">
          Bu kod 1 saat geçerlidir. Eğer bu işlemi siz yapmadıysanız, bu emaili görmezden gelebilirsiniz.
        </p>
      </div>
      <p style="text-align: center; color: #95a5a6; font-size: 12px; margin-top: 20px;">
        © 2024 Battle City. Tüm hakları saklıdır.
      </p>
    </div>`;
  return sendMail({ to, subject, text, html });
}
