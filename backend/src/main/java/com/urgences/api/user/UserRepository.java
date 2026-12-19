package com.urgences.api.user;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface UserRepository extends JpaRepository<User, Long> {

    Optional<User> findByEmailIgnoreCase(String email);

    boolean existsByEmailIgnoreCase(String email);

    /** Verrou sur la ligne du patient : sérialise ses créations de SOS (une seule demande active). */
    // FOR UPDATE simple est compatible avec MySQL et MariaDB, y compris sans clause OF.
    @Query(value = "SELECT * FROM users WHERE id = :id FOR UPDATE", nativeQuery = true)
    Optional<User> lockById(Long id);
}
