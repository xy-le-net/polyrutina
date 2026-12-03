package com.example.polyrutina

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.io.File
import java.io.FileOutputStream
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.security.KeyStore
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

// Encrypts the database-lineage UUID with a non-exportable
// Android Keystore key.
internal class InstallationIdentityStore(private val noBackupFilesDir: File) {
    private val keyAlias = "polyrutina_origin_wrap_v1"
    private val valueFile = File(noBackupFilesDir, "journal_origin.enc")

    fun getOrCreateOriginKey(): String {
        if (valueFile.exists()) return decrypt(valueFile.readBytes())
        return replaceOriginKey()
    }

    fun replaceOriginKey(): String {
        val originKey = UUID.randomUUID().toString()
        encrypt(originKey).also(::writeAtomically)
        return originKey
    }

    private fun encrypt(value: String): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, loadOrCreateKey())
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        return cipher.iv + encrypted
    }

    private fun decrypt(value: ByteArray): String {
        if (value.size <= 12) {
            throw IllegalStateException("Stored journal identity is incomplete")
        }
        val iv = value.copyOfRange(0, 12)
        val encrypted = value.copyOfRange(12, value.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, loadOrCreateKey(), GCMParameterSpec(128, iv))
        return cipher.doFinal(encrypted).toString(Charsets.UTF_8)
    }

    private fun loadOrCreateKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(keyAlias, null) as? SecretKey
        if (existing != null) return existing

        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore",
        )
        generator.init(
            KeyGenParameterSpec.Builder(
                keyAlias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generator.generateKey()
    }

    private fun writeAtomically(value: ByteArray) {
        if (!noBackupFilesDir.exists() && !noBackupFilesDir.mkdirs()) {
            throw IllegalStateException("Could not create identity storage")
        }
        val temporary = File(noBackupFilesDir, "${valueFile.name}.tmp")
        FileOutputStream(temporary).use { output ->
            output.write(value)
            output.fd.sync()
        }
        Files.move(
            temporary.toPath(),
            valueFile.toPath(),
            StandardCopyOption.REPLACE_EXISTING,
            StandardCopyOption.ATOMIC_MOVE,
        )
    }
}
