package com.clupai.tempo.domain

import org.junit.Assert.assertEquals
import org.junit.Test

class SeedTest {
    // Values from node: [...id].reduce((a, c) => a * 31 + c.charCodeAt(0), 7) | 0
    @Test fun `synth seed matches JS for long ids`() {
        assertEquals(-372898816, synthSeed("alexandrab12"))
    }

    @Test fun `synth seed matches JS for short ids`() {
        assertEquals(js("maya"), synthSeed("maya"))
    }

    private fun js(id: String): Int = id.fold(7) { a, c -> a * 31 + c.code }
}
