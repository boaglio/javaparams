package com.javaparams;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

/** In production /actuator is open to everyone, so it must only say if the app is up. */
@SpringBootTest(properties = {
        "management.endpoints.web.base-path=/actuator",
        "javaparams.db.file=${java.io.tmpdir}/javaparams-test-${random.uuid}.json"
})
@AutoConfigureMockMvc
@ActiveProfiles("prod")
class ProdActuatorTest {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void healthHasNoDetails() throws Exception {
        mockMvc.perform(get("/actuator/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"))
                .andExpect(jsonPath("$.components").doesNotExist());
    }

    @Test
    void otherEndpointsAreNotExposed() throws Exception {
        mockMvc.perform(get("/actuator/mappings")).andExpect(status().isNotFound());
        mockMvc.perform(get("/actuator/info")).andExpect(status().isNotFound());
    }
}
